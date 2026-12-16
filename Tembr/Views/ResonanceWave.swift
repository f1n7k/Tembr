import SwiftUI

/// Волна Резонанса: много тонких светящихся линий, которые сходятся в узлах и расходятся лентой.
struct ResonanceWave: View {
    var colors: [Color]
    var level: CGFloat = 0.6
    var isActive: Bool = true
    var live: Bool = false

    @Environment(\.scenePhase) var scenePhase

    var body: some View {
        let paused = !isActive || scenePhase != .active
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let l = live && AudioFX.level > 0.001 ? min(1.2, 0.3 + CGFloat(AudioFX.level) * 3) : level
            ZStack {
                WaveLines(time: t, level: l, colors: colors, lines: 14, lineWidth: 4.0)
                    .blur(radius: 10)
                    .opacity(0.7)
                WaveLines(time: t, level: l, colors: colors, lines: 14, lineWidth: 1.3)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct WaveLines: View {
    let time: Double
    let level: CGFloat
    let colors: [Color]
    let lines: Int
    let lineWidth: CGFloat

    var body: some View {
        Canvas { ctx, size in
            ctx.blendMode = .plusLighter
            let h = Double(size.height)
            let midY = h / 2.0
            let shading = GraphicsContext.Shading.linearGradient(
                Gradient(colors: colors),
                startPoint: CGPoint(x: 0, y: midY),
                endPoint: CGPoint(x: Double(size.width), y: midY)
            )
            let steps = 80
            let lv = Double(level)
            let p1 = time * 2.4
            let p2 = time * 1.7 + 1.3

            for i in 0..<lines {
                let f = Double(i) / Double(max(lines - 1, 1))
                var path = Path()
                for s in 0...steps {
                    let nx = Double(s) / Double(steps)
                    let env = pow(sin(nx * Double.pi), 0.8)
                    let w1 = sin(nx * 7.0 + p1)
                    let w2 = sin(nx * 3.6 - p2 + f * 1.8)
                    let pulse = 0.75 + 0.25 * sin(time * 3.2 + nx * 5.0)
                    let v = (1.0 - f) * w1 + f * w2
                    let y = midY + h * 0.42 * lv * env * pulse * v
                    let x = Double(size.width) * nx
                    if s == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                let edge = 1.0 - abs(f - 0.5) * 2.0
                ctx.opacity = 0.35 + 0.65 * edge
                ctx.stroke(path, with: shading, lineWidth: lineWidth)
            }
        }
    }
}
