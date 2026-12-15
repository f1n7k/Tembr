import SwiftUI

/// Светящаяся волна Резонанса: несколько полупрозрачных лент с градиентом и свечением.
/// `level` (0...1) задаёт амплитуду. Позже сюда подставим реальную громкость трека.
struct ResonanceWave: View {
    var colors: [Color]
    var level: CGFloat = 0.5
    var isActive: Bool = true

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let paused = !isActive || scenePhase != .active
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                WaveLayer(time: t, level: level, colors: colors)
                    .blur(radius: 14)
                    .opacity(0.85)
                WaveLayer(time: t, level: level, colors: colors)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct WaveLayer: View {
    let time: Double
    let level: CGFloat
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let midY = size.height / 2
            let steps = 90
            let gradient = Gradient(colors: colors)
            let start = CGPoint(x: 0, y: midY)
            let end = CGPoint(x: size.width, y: midY)

            for layer in 0..<3 {
                let l = Double(layer)
                let phase = time * (0.55 + l * 0.22) + l * 1.7
                let amp = size.height * 0.30 * level * CGFloat(1.0 - l * 0.22)

                var upper = Path()
                var lower = Path()
                var points: [(CGFloat, CGFloat, CGFloat)] = []

                for s in 0...steps {
                    let nx = Double(s) / Double(steps)
                    let x = size.width * CGFloat(nx)
                    let env = pow(sin(nx * Double.pi), 0.6)
                    let a = sin(nx * 2.0 * Double.pi * 1.2 + phase)
                    let b = sin(nx * 2.0 * Double.pi * 1.35 + phase * 1.25 + 0.9)
                    let yA = midY + amp * CGFloat(env * a)
                    let yB = midY + amp * 0.8 * CGFloat(env * b)
                    points.append((x, yA, yB))
                }

                for (i, p) in points.enumerated() {
                    if i == 0 {
                        upper.move(to: CGPoint(x: p.0, y: p.1))
                        lower.move(to: CGPoint(x: p.0, y: p.2))
                    } else {
                        upper.addLine(to: CGPoint(x: p.0, y: p.1))
                        lower.addLine(to: CGPoint(x: p.0, y: p.2))
                    }
                }

                var ribbon = upper
                for p in points.reversed() {
                    ribbon.addLine(to: CGPoint(x: p.0, y: p.2))
                }
                ribbon.closeSubpath()

                ctx.fill(ribbon,
                         with: .linearGradient(gradient, startPoint: start, endPoint: end))
                ctx.opacity = 0.9
                ctx.stroke(upper,
                           with: .linearGradient(gradient, startPoint: start, endPoint: end),
                           lineWidth: 1.6)
                ctx.stroke(lower,
                           with: .linearGradient(gradient, startPoint: start, endPoint: end),
                           lineWidth: 1.0)
                ctx.opacity = 1.0
            }
        }
    }
}
