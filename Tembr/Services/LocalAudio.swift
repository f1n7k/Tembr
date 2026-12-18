import AVFoundation
import UIKit

enum LocalAudio {
    struct Meta {
        var title: String?
        var artist: String?
        var duration: Double
        var artwork: Data?
    }

    static func readMetadata(_ url: URL) async -> Meta {
        let asset = AVURLAsset(url: url)
        var meta = Meta(title: nil, artist: nil, duration: 0, artwork: nil)
        if let d = try? await asset.load(.duration).seconds, d.isFinite { meta.duration = d }
        // Some containers expose cover art only in format-specific metadata (ID3/iTunes).
        let formatMetadata = (try? await asset.load(.metadata)) ?? []
        let commonMetadata = (try? await asset.load(.commonMetadata)) ?? []
        for item in formatMetadata + commonMetadata {
                guard let key = item.commonKey else { continue }
                if key == .commonKeyTitle {
                    meta.title = try? await item.load(.stringValue)
                } else if key == .commonKeyArtist {
                    meta.artist = try? await item.load(.stringValue)
                } else if key == .commonKeyArtwork {
                    meta.artwork = try? await item.load(.dataValue)
                }
        }
        return meta
    }
}

/// Сворачивает клавиатуру при тапе в любое место, кроме полей ввода.
final class KeyboardDismisser: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardDismisser()
    private var installed = false

    static func hide() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }

    func install() {
        guard !installed else { return }
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })
        guard let w = window else { return }
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        w.addGestureRecognizer(tap)
        installed = true
    }

    @objc private func handleTap() { KeyboardDismisser.hide() }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var v: UIView? = touch.view
        while let view = v {
            if view is UITextField || view is UITextView { return false }
            v = view.superview
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
