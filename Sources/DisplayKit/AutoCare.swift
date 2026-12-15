import Foundation

// MARK: Dahili ekrana senkron

/// Harici ekranın hedef parlaklığı: dahili ekran yüzdesi + öğrenilen fark, ekranın kendi ölçeğinde.
public func syncedBrightness(source: Int, offset: Int, max: Int) -> Int {
    let percent = min(Swift.max(source + offset, 0), 100)
    return Int((Double(percent) * Double(max) / 100).rounded())
}

/// Kullanıcı harici ekranı elle ayarlayınca, o andaki dahili ekrana göre farkı öğrenir (yüzde puanı, ±40 sınırlı).
public func learnedOffset(displayValue: Int, displayMax: Int, source: Int) -> Int {
    guard displayMax > 0 else { return 0 }
    let percent = Int((Double(displayValue) * 100 / Double(displayMax)).rounded())
    return min(max(percent - source, -40), 40)
}

/// 1 puanlık oynamalar harici ekrana her saniye yazılmasın diye eşik.
public func shouldApplySync(lastSource: Int?, source: Int) -> Bool {
    guard let last = lastSource else { return true }
    return abs(source - last) >= 2
}

// MARK: Beni kurtar

/// Ekran okunamayacak kadar karardıysa dönülecek güvenli değerler. Kontrast ve ses kullanıcıya aittir, dokunulmaz.
public func rescueTargets(supported: Set<Control>, maxes: [Control: Int]) -> [Control: Int] {
    var out: [Control: Int] = [:]
    if supported.contains(.softDim) { out[.softDim] = 0 }
    if supported.contains(.brightness) {
        out[.brightness] = Int((Double(maxes[.brightness] ?? 100) * 0.7).rounded())
    }
    return out
}

// MARK: Göz sağlığı

/// 20-20-20 hatırlatıcısı ve boşta kısma için saf durum makinesi; `tick` saniyede bir çağrılır.
public struct EyeCare {
    public enum Event: Equatable { case remind, dim, undim }

    public var remind: Bool
    public var dimWhenIdle: Bool
    public var breakInterval: TimeInterval = 20 * 60
    public var idleDimAfter: TimeInterval = 5 * 60
    /// Bu kadar boşta kalmak başlı başına bir mola sayılır ve hatırlatma saatini sıfırlar.
    public var naturalBreakIdle: TimeInterval = 2 * 60

    private var activeSince: Date
    private var dimmed = false

    public init(start: Date, remind: Bool, dimWhenIdle: Bool) {
        self.activeSince = start
        self.remind = remind
        self.dimWhenIdle = dimWhenIdle
    }

    public mutating func tick(now: Date, idle: TimeInterval) -> Event? {
        if idle >= naturalBreakIdle || !remind { activeSince = now }
        if dimmed && (!dimWhenIdle || idle < idleDimAfter) {
            dimmed = false
            activeSince = now
            return .undim
        }
        if dimWhenIdle && !dimmed && idle >= idleDimAfter {
            dimmed = true
            return .dim
        }
        if remind && !dimmed && now.timeIntervalSince(activeSince) >= breakInterval {
            activeSince = now
            return .remind
        }
        return nil
    }
}

// MARK: Zamanlayıcı aralığı

/// Bakım zamanlayıcısının bir sonraki uyanma aralığı (saniye); yapılacak iş yoksa `nil` (zamanlayıcı hiç kurulmaz).
/// Sabit saniyelik yoklama yerine, işin gerektirdiği kadar seyrek uyanılır.
public func careInterval(sync: Bool, syncRecentlyChanged: Bool, eye: Bool, dimmed: Bool) -> TimeInterval? {
    if dimmed { return 1 }
    var candidates: [TimeInterval] = []
    if sync { candidates.append(syncRecentlyChanged ? 1 : 3) }
    if eye { candidates.append(10) }
    return candidates.min()
}
