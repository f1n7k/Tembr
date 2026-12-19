import SwiftUI

/// Live audio-reactive wave with a quieter, continuously moving idle state.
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
            let bass = live ? CGFloat(AudioFX.bassLevel) : max(0.025, level * 0.34)
            let mid = live ? CGFloat(AudioFX.midLevel) : max(0.018, level * 0.22)
            let vocal = live ? CGFloat(AudioFX.vocalLevel) : max(0.025, level * 0.30)
            ZStack {
                WaveLines(time: t, bass: bass, mid: mid, vocal: vocal,
                          colors: colors, lines: 18, lineWidth: 4)
                    .animation(.easeInOut(duration: 0.68), value: live)
                    .blur(radius: 10).opacity(0.72)
                WaveLines(time: t, bass: bass, mid: mid, vocal: vocal,
                          colors: colors, lines: 18, lineWidth: 1.45)
                    .animation(.easeInOut(duration: 0.68), value: live)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct WaveLines: View, Animatable {
    let time: Double
    var bass: CGFloat
    var mid: CGFloat
    var vocal: CGFloat
    let colors: [Color]
    let lines: Int
    let lineWidth: CGFloat

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(bass, AnimatablePair(mid, vocal)) }
        set {
            bass = newValue.first
            mid = newValue.second.first
            vocal = newValue.second.second
        }
    }

    var body: some View {
        Canvas { ctx, size in
            ctx.blendMode = .plusLighter
            let h = Double(size.height), midY = Double(size.height) / 2
            let shading = GraphicsContext.Shading.linearGradient(
                Gradient(colors: colors),
                startPoint: CGPoint(x: 0, y: midY),
                endPoint: CGPoint(x: Double(size.width), y: midY)
            )
            let steps = 96
            let p1 = time * 2.7, p2 = time * 1.9 + 1.3
            for i in 0..<lines {
                let f = Double(i) / Double(max(lines - 1, 1))
                let band = i / max(lines / 3, 1)
                let measured: CGFloat
                let bandScale: Double
                switch min(band, 2) {
                case 0:
                    measured = bass
                    bandScale = 1.18
                case 1:
                    measured = mid
                    bandScale = 0.62
                default:
                    measured = vocal
                    bandScale = 1.08
                }
                let amplitude = Double(min(max(measured, 0), 1)) * bandScale
                var path = Path()
                for s in 0...steps {
                    let nx = Double(s) / Double(steps)
                    let env = pow(sin(nx * Double.pi), 0.8)
                    let w1 = sin(nx * 7 + p1)
                    let w2 = sin(nx * 3.6 - p2 + f * 1.8)
                    let pulse = 0.82 + 0.18 * sin(time * 3.5 + nx * 5)
                    let v = (1 - f) * w1 + f * w2
                    let y = midY + h * 0.46 * amplitude * env * pulse * v
                    let x = Double(size.width) * nx
                    if s == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                let edge = 1 - abs(f - 0.5) * 2
                ctx.opacity = 0.35 + 0.65 * edge
                ctx.stroke(path, with: shading, lineWidth: lineWidth)
            }
        }
    }
}
