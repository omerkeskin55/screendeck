import Foundation

public protocol Scheduler: AnyObject {
    func after(milliseconds: Int, _ work: @escaping () -> Void)
}

/// Seri bir kuyrukta çalışır; DDC gibi engelleyen işler ana iş parçacığına binmez.
public final class DispatchScheduler: Scheduler {
    private let queue: DispatchQueue
    public init(label: String = "EkranKontrol.display") { queue = DispatchQueue(label: label) }
    public func after(milliseconds: Int, _ work: @escaping () -> Void) {
        queue.asyncAfter(deadline: .now() + .milliseconds(milliseconds), execute: work)
    }
}

public enum DisplayStatus: Equatable { case ok, unresponsive }

/// Tek bir ekranın değerlerini tutar; yazmaları birleştirir, aralıklı gönderir ve geri okuyarak doğrular.
public final class DisplayController {
    public let identity: DisplayIdentity
    public let name: String
    public let isBuiltIn: Bool
    public var onChange: (() -> Void)?

    private let backends: [DisplayBackend]
    private let scheduler: Scheduler
    private let lock = NSLock()
    private var _status: DisplayStatus = .ok
    private var _values: [Control: ControlValue] = [:]
    private var pending: [Control: Int] = [:]
    private var flushScheduled = false

    private static let writeSpacingMs = 100
    private static let writeAttempts = 3
    private static let readbackTolerance = 1

    public init(identity: DisplayIdentity, name: String, isBuiltIn: Bool,
                backends: [DisplayBackend], scheduler: Scheduler) {
        self.identity = identity
        self.name = name
        self.isBuiltIn = isBuiltIn
        self.backends = backends
        self.scheduler = scheduler
    }

    public var supported: Set<Control> { backends.reduce(into: []) { $0.formUnion($1.supported) } }
    public var status: DisplayStatus { locked { _status } }
    public var values: [Control: ControlValue] { locked { _values } }

    private func backend(for c: Control) -> DisplayBackend? { backends.first { $0.supported.contains(c) } }
    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }

    /// Ekranın mevcut değerlerini okur. Engelleyebilir; arka plan kuyruğunda çağrılmalı.
    public func refresh() {
        for c in Control.allCases {
            guard let b = backend(for: c) else { continue }
            do {
                let v = try b.read(c)
                locked { _values[c] = v }
            } catch DDCError.unsupported {
                continue
            } catch {
                markUnresponsive()
                break
            }
        }
        onChange?()
    }

    public func retry() {
        locked { _status = .ok }
        refresh()
    }

    public func set(_ c: Control, _ value: Int) {
        let accepted: Bool = locked {
            guard _status == .ok, backend(for: c) != nil else { return false }
            pending[c] = value
            if let known = _values[c] {
                _values[c] = ControlValue(current: min(max(value, 0), known.max), max: known.max)
            }
            if !flushScheduled { flushScheduled = true; scheduleFlush() }
            return true
        }
        if accepted { onChange?() }
    }

    private func scheduleFlush() {
        scheduler.after(milliseconds: Self.writeSpacingMs) { [weak self] in self?.flush() }
    }

    private func markUnresponsive() {
        locked { _status = .unresponsive; pending.removeAll() }
    }

    private func flush() {
        let job: (Control, Int)? = locked {
            flushScheduled = false
            guard _status == .ok,
                  let c = Control.allCases.first(where: { pending[$0] != nil }),
                  let v = pending.removeValue(forKey: c) else { return nil }
            return (c, v)
        }
        guard let (c, requested) = job, let b = backend(for: c) else { return }
        do {
            let knownMax = locked { _values[c]?.max }
            let max = try knownMax ?? b.read(c).max
            let target = min(Swift.max(requested, 0), max)
            var verified = false
            for _ in 1...Self.writeAttempts {
                try b.write(c, target)
                let readBack = try b.read(c)
                if abs(readBack.current - target) <= Self.readbackTolerance {
                    locked { _values[c] = readBack }
                    verified = true
                    break
                }
            }
            if !verified { markUnresponsive() }
        } catch {
            markUnresponsive()
        }
        locked {
            if _status == .ok, !pending.isEmpty, !flushScheduled { flushScheduled = true; scheduleFlush() }
        }
        onChange?()
    }
}
