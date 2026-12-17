# Tembr project state

## Baseline
- SwiftUI iOS app, deployment target iOS 17.
- Xcode project generated from `project.yml` with XcodeGen.
- Last known successful unsigned IPA before Stage 7: Actions build #32, commit `748495ca89df90a44d0aa0ff2af75156e27d52ca`.

## Stage 7A — implemented in source
### Runtime and UX fixes
- EQ drag locks the selected band from the gesture's start coordinate; horizontal movement no longer reselects an adjacent band during the same drag.
- Mini-player uses a high-priority horizontal drag gesture and reports its active swipe state to RootView; root tab navigation suppresses its own swipe while the mini-player is handling a horizontal drag. Vertical mini-player drags are ignored.
- Removed redundant bottom content margins from the main scrollable screens. The root `.safeAreaInset(edge: .bottom)` is the single source of bottom-panel reservation.
- Resonance now builds candidates from weighted liked/favorite artists, preferred-genre searches and Audius trending; it filters liked/disliked tracks, deduplicates, rotates recently shown IDs, supports 12-track incremental batches, and reports empty/error/loading states. Manual refresh does not start playback.

### Source Registry and adapters
- Added persistent `SourceRegistry` descriptors with stable IDs, display metadata, base URLs, adapter kind, capabilities, authorization requirement, enabled state, priority, availability and last-check timestamp.
- Registry ordering drives the order of enabled MusicHub providers. Existing `MusicSource` raw values and persisted `api.off.*` preferences are preserved.
- Added `MusicSourceAdapter` and `BuiltInMusicSourceAdapter`; MusicHub track/artist lookups now route through adapters while preserving existing provider APIs and Track/Artist models.
- Added settings UI for enable/disable, priority reordering, availability checks, custom HTTPS browser sources, and embedded WKWebView navigation.
- Added a versioned JSON source catalog at `source-catalog.json`. Catalog fetch is pinned to this repository's HTTPS raw-content host, payload size and schema are checked, catalog domains are allowlisted, and remote data cannot execute code.
- Spotify, YouTube, YouTube Music, Hitmo and DriveMusic are currently catalog/browser entries only. Official metadata/playback APIs are not represented as integrated. The browser does not extract hidden streams or bypass access restrictions.
- Hitmo browser entry currently points to `https://rus.hitmos.fm`; DriveMusic points to `https://ru.drivemusic.me`. These domains were selected from current public search evidence and may change.

## Existing functionality retained
- Six-band RBJ peaking EQ DSP, user presets and headroom.
- Optional local Qwen2.5 GGUF chat via LocalLLMClient.
- LRCLIB lyric lookup, accelerometer shake detection and artwork-derived accents.
- Existing Audius, Jamendo, SoundCloud, Internet Archive, Openverse, iTunes, Deezer and radio providers.
- Library likes/dislikes, playlists, downloads and JSON backup/import.

## Not completed
- Official Spotify API/OAuth integration and playback.
- Official YouTube Data API / embedded player integration.
- A supported official YouTube Music API integration.
- Lawful download/import integration from Hitmo or DriveMusic; those remain browser-only until a clearly permitted download flow is established.
- Source adapter implementations for newly added third-party APIs beyond the existing providers.
- EQ interaction unit tests for band selection, out-of-bounds coordinates, dB clamping and half-decibel rounding are included in an XcodeGen test target and CI workflow; their first run is still pending.
- Device-level runtime testing and full safe-area/gesture regression testing on physical iPhones.

## Verification
- Stage 7 changes and the unit-test target have been committed to `main`; GitHub Actions workflows were triggered by the pushes.
- The latest Stage 7 source and tests have not yet been confirmed by a completed successful build. Do not distribute an IPA until a final Actions run succeeds and its artifact is verified.
- No physical iPhone runtime test has been performed for Stage 7.
