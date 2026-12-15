import Foundation

/// Her gün belirli saatte uygulanacak ön ayar.
public struct PresetSchedule: Codable, Hashable {
    public var presetName: String
    public var hour: Int
    public var minute: Int
    public init(presetName: String, hour: Int, minute: Int) {
        self.presetName = presetName
        self.hour = hour
        self.minute = minute
    }
}

/// `(after, now]` aralığında vakti gelen programlardan en son olanı. Uykudan sonra kaçan saatler de yakalanır;
/// birden fazla kaçtıysa yalnızca en yenisi uygulanır.
public func latestDueSchedule(_ schedules: [PresetSchedule], after last: Date, upTo now: Date,
                              calendar: Calendar = .current) -> PresetSchedule? {
    var best: (when: Date, schedule: PresetSchedule)?
    for s in schedules {
        guard var occurrence = calendar.date(bySettingHour: s.hour, minute: s.minute, second: 0, of: now) else { continue }
        if occurrence > now, let yesterday = calendar.date(byAdding: .day, value: -1, to: occurrence) { occurrence = yesterday }
        guard occurrence > last, occurrence <= now else { continue }
        if best == nil || occurrence >= best!.when { best = (occurrence, s) }
    }
    return best?.schedule
}
