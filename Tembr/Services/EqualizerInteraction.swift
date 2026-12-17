import Foundation

/// Pure coordinate transforms shared by the EQ gesture and its unit tests.
enum EqualizerInteraction {
    static func bandIndex(forX x: CGFloat, width: CGFloat, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let safeWidth = max(width, 1)
        let clampedX = min(max(x, 0), safeWidth)
        return (0..<count).min { lhs, rhs in
            let leftX = CGFloat(lhs) / CGFloat(max(count - 1, 1)) * safeWidth
            let rightX = CGFloat(rhs) / CGFloat(max(count - 1, 1)) * safeWidth
            return abs(leftX - clampedX) < abs(rightX - clampedX)
        } ?? 0
    }

    static func gain(forY y: CGFloat, height: CGFloat) -> Double {
        let safeHeight = max(height, 1)
        let raw = 12.0 - Double(y / safeHeight) * 24.0
        let bounded = min(max(raw, -12.0), 12.0)
        return (bounded * 2.0).rounded() / 2.0
    }
}
