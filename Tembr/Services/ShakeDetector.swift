import Foundation
import CoreMotion

@MainActor
final class ShakeDetector: ObservableObject {
    private let motion = CMMotionManager()
    private var lastTrigger = Date.distantPast
    private var callback: (() -> Void)?
    private var wasAboveThreshold = false

    func start(onShake: @escaping () -> Void) {
        callback = onShake
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
        motion.accelerometerUpdateInterval = 0.12
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let magnitude = sqrt(data.acceleration.x * data.acceleration.x + data.acceleration.y * data.acceleration.y + data.acceleration.z * data.acceleration.z)
            let threshold = 2.35
            let now = Date()
            if magnitude > threshold && !self.wasAboveThreshold && now.timeIntervalSince(self.lastTrigger) > 1.8 {
                self.lastTrigger = now
                self.callback?()
            }
            self.wasAboveThreshold = magnitude > 1.45
        }
    }

    func stop() {
        motion.stopAccelerometerUpdates()
        callback = nil
        wasAboveThreshold = false
    }
}
