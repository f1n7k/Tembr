# Tembr project state

## Current baseline
- SwiftUI iOS app, deployment target iOS 17.
- Xcode project is generated from `project.yml` with XcodeGen.
- Existing provider integrations, library backup/import, downloads, player, and recommendation algorithm are retained.

## Changes in this archive
- Reworked the six-band EQ DSP using RBJ peaking biquads and the correct Direct Form II Transposed feedback coefficient (`a1`). Added synchronized settings snapshots, gain bounds, headroom, and RMS/peak metering with attack/release smoothing.
- Replaced the EQ sliders-only page with a six-point draggable curve, dB labels, built-in music presets, and user presets.
- Added optional Qwen2.5 1.5B/3B GGUF local chat via LocalLLMClient + llama.cpp, with on-demand model download, local chat history, preference context from likes/artists/playlists, progress and cancellation UI. Model files are large (about 1.12 GB and 2.1 GB respectively); 3B may exceed practical memory headroom on older iPhones.
- Added LRCLIB text lookup. Synced LRC content is currently shown as timestamped text; karaoke-style line synchronization is not implemented.
- Added accelerometer shake detection with cooldown and an optional setting; recommendation refresh can start a crossfade to the newly built set.
- Added horizontal tab navigation with direction/vertical-motion checks and a settings toggle.
- Added horizontal swipe next/previous on the mini-player.
- Added artwork-derived accent colors and a Resonance screen refresh with a larger play control, branded header, audio-reactive background, profile insight, and a shared matched-geometry mini-player between Resonance and other tabs.
- Added `BEDROCK_RESEARCH.md` describing the current server architecture and why Bedrock is not yet embedded or connected.

## Not completed / must not be represented as complete
- Bedrock gRPC/provider integration and on-device Go server embedding.
- Full dynamic wallpaper/background extraction beyond accent colors.
- True matched-geometry page transitions for the entire four-tab content; current gesture navigation switches tabs with a native spring animation.
- Karaoke synchronized lyrics highlighting.
- Full AI-generated explanation cards on every recommendation and AI-assisted natural-language search routing.
- Full AVAudioEngine migration. The existing AVPlayer + MTAudioProcessingTap pipeline remains in use.
- A real Xcode/iPhone build or runtime test has not been run in this environment.

## Build
Run `xcodegen generate`, then build the `Tembr` scheme with Xcode 16+ on macOS. Swift Package Manager resolves LocalLLMClient 0.5.0 and its llama.cpp backend.

The GitHub Actions workflow enables `IDEPackageEnablePrebuilts` before building. This is the setting recommended by LocalLLMClient 0.5.0 release notes for Xcode 16.4+ to support its Swift macros.
