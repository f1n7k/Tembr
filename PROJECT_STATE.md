# Tembr project state

## Current baseline
- SwiftUI iOS app, deployment target iOS 17.
- Xcode project is generated from `project.yml` with XcodeGen.
- Existing provider integrations, library backup/import, downloads, player, and recommendation algorithm are retained.
- Last known successful unsigned IPA build: GitHub Actions #32, commit `748495ca89df90a44d0aa0ff2af75156e27d52ca`.

## Stage 7A — runtime fixes and recommendation pipeline
- EQ drag now locks the selected band using the gesture's start coordinate, so horizontal finger movement cannot switch the active band mid-drag.
- Mini-player track navigation now uses a high-priority horizontal drag gesture, separating swipe handling from the track-title tap target; vertical drags remain ignored.
- Resonance now builds a broader candidate pool from weighted favorite artists, genre searches and Audius trending, filters liked/disliked items, deduplicates results, tracks recently shown IDs, and supports incremental 12-track pages.
- Resonance exposes loading-more, empty/error messaging and a real refresh state. Refresh does not start playback; shake-to-refresh retains its existing optional crossfade behavior.
- Removed the extra bottom content margin from the Resonance scroll view; the root safe-area inset is responsible for reserving space for the bottom player/tab bar.

## Existing functionality retained
- Six-band RBJ peaking EQ DSP, user presets, and headroom.
- Optional local Qwen2.5 GGUF chat through LocalLLMClient.
- LRCLIB lyric lookup, accelerometer shake detection, artwork-derived accents.
- Audius, Jamendo, SoundCloud, Internet Archive, Openverse, iTunes, Deezer and radio provider code.
- Library likes/dislikes, playlists, downloads and JSON backup/import.

## Not completed / must not be represented as complete
- Source Registry / Source Adapter architecture and remote configuration catalog.
- Spotify, YouTube, YouTube Music, Hitmo and DriveMusic integrations.
- Full safe-area audit across every nested screen.
- Device-level gesture and runtime testing.
- Build #32 is the last verified build; Stage 7A changes have not yet been built.

## Build and verification
- Workflow: `xcodegen generate`, then unsigned Release build on GitHub Actions macOS runner.
- No Xcode/iPhone runtime test has been performed for Stage 7A yet.
- Do not claim device behavior or external API availability until verified.
