# Tembr project state

## Baseline
- SwiftUI iOS app, deployment target iOS 17.
- Xcode project generated from `project.yml` with XcodeGen.
- Displayed app version: Beta 1.7 (`CFBundleShortVersionString=1.7`).
- Build number: 2.
- Stage 7A source is on `feature/artwork-playlists-player-ux`; PR #1 remains open and must pass CI before merging.

## Stage 7A — implemented in source
### Runtime and UX fixes
- EQ drag locks the selected band from the gesture's start coordinate; horizontal movement no longer reselects an adjacent band during the same drag.
- Mini-player uses a high-priority horizontal drag gesture and reports its active swipe state to RootView; root tab navigation suppresses its own swipe while the mini-player is handling a horizontal drag. Vertical mini-player drags are ignored.
- Removed redundant bottom content margins from the main scrollable screens. The root `.safeAreaInset(edge: .bottom)` is the single source of bottom-panel reservation.
- Resonance builds candidates from weighted liked/favorite artists, preferred-genre searches and Audius trending; it filters liked/disliked tracks, deduplicates, rotates recently shown IDs, supports 12-track incremental batches, and reports empty/error/loading states. Manual refresh does not start playback.

### Source Registry and adapters
- Added persistent `SourceRegistry` descriptors with stable IDs, display metadata, base URLs, adapter kind, capabilities, authorization requirement, enabled state, priority, availability and last-check timestamp.
- Registry ordering drives the order of enabled MusicHub providers. Existing `MusicSource` raw values and persisted `api.off.*` preferences are preserved.
- Added `MusicSourceAdapter` and `BuiltInMusicSourceAdapter`; MusicHub track/artist lookups route through adapters while preserving existing provider APIs and Track/Artist models.
- Added settings UI for enable/disable, priority reordering, availability checks, custom HTTPS browser sources, and embedded WKWebView navigation.
- Added a versioned JSON source catalog at `source-catalog.json`. Catalog fetch is pinned to this repository's HTTPS raw-content host, payload size and schema are checked, catalog domains are allowlisted, and remote data cannot execute code.
- Spotify, YouTube, YouTube Music, Hitmo and DriveMusic are currently catalog/browser entries only. Official metadata/playback APIs are not represented as integrated. The browser does not extract hidden streams or bypass access restrictions.

## Stage 10 — Audio Engine (planned)
- Preserve the existing AVPlayer + MTAudioProcessingTap playback/DSP architecture unless measurements show it cannot meet a requirement; do not perform a risky wholesale rewrite to AVAudioEngine.
- Harden the current crossfade lifecycle: explicit outgoing/incoming player ownership, observer cleanup, cancellation on manual track changes, pause/resume behavior, repeat/shuffle edge cases, and no overlapping stale timers.
- Add optional gapless playback/preloading for compatible local tracks and sources that expose stable direct stream URLs; gracefully fall back when a provider requires a fresh playable-URL request.
- Add optional per-track loudness normalization with safe gain limits and headroom protection; keep it separate from the six-band EQ.
- Verify that EQ, frequency metering, resonance animation and lock-screen/remote commands remain stable during track transitions and background playback.
- Add focused unit tests for transition state decisions and loudness-gain calculations, plus CI build/test verification. Physical-device listening tests remain required for audio quality.

## Deferred
- Stage 8 and Stage 9 are intentionally postponed.
- Stage 11 cross-device synchronization is deferred until the local playback engine is stable.
- Official Spotify API/OAuth integration, official YouTube Data API / embedded player integration, and a supported official YouTube Music API integration remain unimplemented.
- No lawful download/import integration from browser-only sources is assumed.

## CI notes
- GitHub Actions #126 and #127 failed because the workflow passed a literal backslash to `xcodebuild` as an extra build action (`Unknown build action '\\'`). The source-archive job succeeded.
- The build workflow now uses a single-line `xcodebuild` invocation to avoid shell continuation escaping errors.
- Do not distribute an IPA until a fresh Actions run succeeds and its artifact is verified.
