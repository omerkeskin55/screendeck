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
/// `unresponsive` durumu DDC içindir: yazılımla kısma (`.softDim`) gama olduğundan her zaman çalışır.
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
    private var dropped: Set<Control> = []      // ekranın "desteklenmiyor" dediği kontroller
    private var _input: Int?
    private var inputFlushScheduled = false
    private var pendingInput: Int?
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

    public var supported: Set<Control> {
        let all = backends.reduce(into: Set<Control>()) { $0.formUnion($1.supported) }
        return locked { all.subtracting(dropped) }
    }
    public var status: DisplayStatus { locked { _status } }
    public var values: [Control: ControlValue] { locked { _values } }
    /// Ekranın şu anki giriş kaynağı kodu; ekran desteklemiyorsa ya da okunamadıysa `nil`.
    public var inputSource: Int? { locked { _input } }
    private var inputBackend: InputSourceBackend? { backends.lazy.compactMap { $0 as? InputSourceBackend }.first }

    private func backend(for c: Control) -> DisplayBackend? { backends.first { $0.supported.contains(c) } }
    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }

    /// Ekranın mevcut değerlerini okur. Engelleyebilir; arka plan kuyruğunda çağrılmalı.
    /// Bir arka uç hata verirse onun kalan kontrolleri atlanır, diğer arka uçlara (ör. kısma) devam edilir.
    public func refresh() {
        var failed = Set<ObjectIdentifier>()
        for c in Control.allCases {
            guard !locked({ dropped.contains(c) }), let b = backend(for: c), !failed.contains(ObjectIdentifier(b)) else { continue }
            do {
                let v = try b.read(c)
                locked { _values[c] = v }
            } catch DDCError.unsupported {
                drop(c)
            } catch {
                failed.insert(ObjectIdentifier(b))
                if c != .softDim { markUnresponsive() }
            }
        }
        refreshInput()
        onChange?()
    }

    private func refreshInput() {
        guard let b = inputBackend, status == .ok else { return }
        do {
            let code = try b.readInput()
            locked { _input = code }
        } catch DDCError.unsupported {
            locked { _input = nil }
        } catch {
            // Geçici okuma hatası: önceki değer kalır.
        }
    }

    /// Ekranın giriş kaynağını değiştirir. Okuyarak doğrulanmaz: ekran yeni girişte sinyal bulamazsa bu Mac'ten kopabilir.
    public func setInputSource(_ code: Int) {
        let accepted: Bool = locked {
            guard _status == .ok, _input != nil, inputBackend != nil else { return false }
            _input = code
            pendingInput = code
            if !inputFlushScheduled {
                inputFlushScheduled = true
                scheduler.after(milliseconds: Self.writeSpacingMs) { [weak self] in self?.flushInput() }
            }
            return true
        }
        if accepted { onChange?() }
    }

    private func flushInput() {
        let code: Int? = locked { inputFlushScheduled = false; defer { pendingInput = nil }; return pendingInput }
        guard let code, let b = inputBackend else { return }
        for _ in 1...Self.writeAttempts {
            do { try b.writeInput(code); onChange?(); return }
            catch DDCError.unsupported { locked { _input = nil }; onChange?(); return }
            catch { continue }
        }
        markUnresponsive()
        onChange?()
    }

    public func retry() {
        locked { _status = .ok }
        refresh()
    }

    public func set(_ c: Control, _ value: Int) {
        let accepted: Bool = locked {
            guard _status == .ok || c == .softDim, !dropped.contains(c), backend(for: c) != nil else { return false }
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
        locked {
            _status = .unresponsive
            pending = pending.filter { $0.key == .softDim }
        }
    }

    private func drop(_ c: Control) {
        locked { dropped.insert(c); _values[c] = nil; pending[c] = nil }
    }

    private enum Outcome { case verified, failed, unsupported }

    /// Yazar ve geri okuyarak doğrular; geçici hatalarda en fazla 3 kez dener.
    private func perform(_ c: Control, requested: Int, on b: DisplayBackend) -> Outcome {
        var knownMax = locked { _values[c]?.max }
        for _ in 1...Self.writeAttempts {
            do {
                let max = try knownMax ?? b.read(c).max
                knownMax = max
                let target = min(Swift.max(requested, 0), max)
                try b.write(c, target)
                let readBack = try b.read(c)
                if abs(readBack.current - target) <= Self.readbackTolerance {
                    locked {
                        // Yazma sürerken daha yeni bir değer geldiyse onu ezme; yalnızca max'ı güncelle.
                        let current = pending[c] != nil ? (_values[c]?.current ?? readBack.current) : readBack.current
                        _values[c] = ControlValue(current: current, max: readBack.max)
                    }
                    return .verified
                }
            } catch DDCError.unsupported {
                return .unsupported
            } catch {
                continue
            }
        }
        return .failed
    }

    private func flush() {
        let job: (Control, Int)? = locked {
            flushScheduled = false
            guard let c = Control.allCases.first(where: { pending[$0] != nil && (_status == .ok || $0 == .softDim) }),
                  let v = pending.removeValue(forKey: c) else { return nil }
            return (c, v)
        }
        guard let (c, requested) = job, let b = backend(for: c) else { return }
        switch perform(c, requested: requested, on: b) {
        case .verified: break
        case .unsupported: drop(c)
        case .failed: if c == .softDim { locked { pending[c] = nil } } else { markUnresponsive() }
        }
        locked {
            let more = pending.keys.contains { _status == .ok || $0 == .softDim }
            if more, !flushScheduled { flushScheduled = true; scheduleFlush() }
        }
        onChange?()
    }
}
