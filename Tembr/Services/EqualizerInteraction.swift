import Foundation

/// Coordinate transforms and sigmoid interpolation for the six-band EQ.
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

    static func sigmoidSamples(points: [CGPoint], samplesPerSegment: Int = 24) -> [CGPoint] {
        guard points.count > 1 else { return points }
        let count = max(samplesPerSegment, 4)
        let steepness = 10.0
        let low = 1.0 / (1.0 + exp(steepness / 2.0))
        let high = 1.0 / (1.0 + exp(-steepness / 2.0))
        func sigmoid(_ t: Double) -> Double {
            let raw = 1.0 / (1.0 + exp(-steepness * (t - 0.5)))
            return (raw - low) / (high - low)
        }
        var result: [CGPoint] = []
        for segment in 0..<(points.count - 1) {
            let a = points[segment], b = points[segment + 1]
            for step in 0..<count {
                let t = Double(step) / Double(count)
                let eased = sigmoid(t)
                result.append(CGPoint(x: a.x + (b.x - a.x) * t,
                                      y: a.y + (b.y - a.y) * eased))
            }
        }
        if let last = points.last { result.append(last) }
        return result
    }
}
