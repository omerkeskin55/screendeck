import Foundation
@testable import DisplayKit

/// Zamanı elle ilerleten zamanlayıcı.
final class ManualScheduler: Scheduler {
    private(set) var now = 0
    private var tasks: [(due: Int, seq: Int, work: () -> Void)] = []
    private var seq = 0

    func after(milliseconds: Int, _ work: @escaping () -> Void) {
        seq += 1
        tasks.append((now + milliseconds, seq, work))
    }

    func advance(by ms: Int) {
        let target = now + ms
        while let next = tasks.filter({ $0.due <= target }).min(by: { ($0.due, $0.seq) < ($1.due, $1.seq) }) {
            tasks.removeAll { $0.seq == next.seq }
            now = max(now, next.due)
            next.work()
        }
        now = target
    }
}

final class FakeBackend: DisplayBackend {
    var supported: Set<Control>
    var values: [Control: Int]
    var maxes: [Control: Int]
    var attempts: [(control: Control, value: Int, time: Int)] = []
    var failing = false
    var readbackOffset = 0
    var ignoreWrites = false
    var failWriteCount = 0
    var unsupportedControls: Set<Control> = []
    var onWrite: (() -> Void)?
    private let clock: () -> Int

    init(supported: Set<Control> = [.brightness, .contrast, .volume],
         values: [Control: Int] = [.brightness: 50, .contrast: 50, .volume: 10],
         maxes: [Control: Int] = [:],
         clock: @escaping () -> Int = { 0 }) {
        self.supported = supported
        self.values = values
        self.maxes = maxes
        self.clock = clock
    }

    func read(_ c: Control) throws -> ControlValue {
        if failing { throw DDCError.unresponsive }
        if unsupportedControls.contains(c) { throw DDCError.unsupported }
        return ControlValue(current: (values[c] ?? 0) + readbackOffset, max: maxes[c] ?? 100)
    }

    func write(_ c: Control, _ value: Int) throws {
        attempts.append((c, value, clock()))
        if failing { throw DDCError.transport(-1) }
        if failWriteCount > 0 { failWriteCount -= 1; throw DDCError.transport(-1) }
        if unsupportedControls.contains(c) { throw DDCError.unsupported }
        if !ignoreWrites { values[c] = value }
        onWrite?()
    }
}
