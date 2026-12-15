import Foundation

/// Kaydırma miktarlarını birikim yaparak tam adımlara çevirir; artık bir sonraki olaya taşınır.
public struct ScrollAccumulator {
    private var total = 0.0
    public init() {}

    /// Tam adım sayısını döndürür (yukarı pozitif).
    public mutating func add(_ delta: Double) -> Int {
        total += delta
        let steps = Int(total.rounded(.towardZero))
        total -= Double(steps)
        return steps
    }

    /// Fare tekerleği bir çentikte 1, dokunmatik yüzey çok küçük hassas değerler verir (8 birim ≈ 1 adım).
    /// Doğal kaydırma açıkken yön tersine döndüğü için fiziksel "yukarı" her zaman pozitiftir.
    public static func normalized(delta: Double, precise: Bool, invertedFromDevice: Bool) -> Double {
        let scaled = precise ? delta / 8 : delta
        return invertedFromDevice ? -scaled : scaled
    }
}
