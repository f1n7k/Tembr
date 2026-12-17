# Source capability and policy notes

This document separates API capability from what Tembr currently implements. A catalogue entry or browser link is not an API integration.

## Current Tembr implementation

| Source | Current implementation | Search / metadata | Playback / download |
|---|---|---|---|
| Audius | Existing API adapter | Search, artist and track metadata | Existing public stream endpoint |
| Jamendo | Existing API adapter | Search, artist and track metadata; client ID required | Existing API audio URLs; download eligibility still depends on license and provider terms |
| SoundCloud | Existing legacy adapter | Existing search and metadata code | Stream URL only when returned by the provider; current auth flow needs migration and validation |
| Internet Archive | Existing API adapter | Search and metadata | Existing stream resolver; item-level rights vary |
| Openverse | Existing API adapter | Open-license search and metadata | No general playback guarantee |
| Apple/iTunes | Existing API adapter | Search and metadata | Short preview only |
| Deezer | Existing API adapter | Search and metadata | Preview only where returned and available |
| Radio Browser | Existing API adapter | Station search and metadata | Station streams |
| Spotify | Browser catalogue entry only | Official Web API supports catalog search and metadata, but Tembr has not implemented OAuth/API calls | No Tembr playback integration |
| YouTube | Browser catalogue entry only | Official Data API supports public video search and metadata with project credentials and quota | Official embedded player only; no stream extraction, offline copies, audio separation or background-play workaround |
| YouTube Music | Browser catalogue entry only | No supported official public YouTube Music API integration has been implemented | Browser only |
| Hitmo | HTTPS WKWebView browser | User navigates and searches on the site | No automatic extraction or downloading |
| DriveMusic | HTTPS WKWebView browser | User navigates and searches on the site | No automatic extraction or downloading |

## Official platform notes

### Spotify
- Spotify Web API provides catalog search through `GET /v1/search` and returns catalog metadata.
- API access requires OAuth 2.0 access tokens. A native iOS implementation should use the supported authorization flow for public clients rather than embed a client secret.
- The Web Playback SDK requires a Spotify Premium account and is a web SDK, not a native full-track stream URL.
- Spotify content must not be used to train machine-learning or AI models. Tembr does not use Spotify catalog data as model-training data.

References:
- https://developer.spotify.com/personal/documentation/web-api/reference/search
- https://developer.spotify.com/personal/documentation/web-playback-sdk/tutorials/getting-started

### SoundCloud
- The official API documents search, metadata, and track streaming where the track is eligible.
- Current documentation describes OAuth 2.1 with PKCE. Public-resource client-credentials access requires application credentials, including a client secret; SoundCloud currently requires Artist Pro to register API applications.
- Restricted, paywalled, geo-blocked or otherwise blocked tracks may not expose a stream.
- Tembr's existing adapter still uses the older `client_id` query-parameter pattern. Do not treat it as verified against the current auth requirements until it is migrated and tested with valid credentials.

References:
- https://developers.soundcloud.com/docs/api/
- https://developers.soundcloud.com/docs/api/register-app.html

### Deezer
- Tembr currently uses its existing search adapter and resolves a fresh preview URL for playback.
- A preview URL is not equivalent to permission or capability to play the full track. Preview availability is provider- and track-dependent.
- No full-track download or stream extraction is implemented.

Reference:
- https://developers.deezer.com/api

### YouTube
- YouTube Data API supports public video search and metadata, but requires a Google API project and has quota limits. The default `search.list` allowance is 100 calls per day per project under the current published quota model.
- The official IFrame Player API is the supported embedded playback route.
- YouTube developer policies prohibit downloading or storing audiovisual content without prior written approval, separating audio tracks, and enabling background playback through an API client.
- Tembr therefore keeps YouTube browser/embedded-player scope separate from the local audio library and DownloadManager.

References:
- https://developers.google.com/youtube/data/getting-started
- https://developers.google.com/youtube/iframe_api_reference
- https://developers.google.com/youtube/terms/developer-policies/

### YouTube Music
- No supported official public YouTube Music API is currently wired into Tembr.
- Unofficial/private endpoints are deliberately not used. The current entry is a browser shortcut only.

## Download and rights boundary

A website being viewable or offering a button does not establish that Tembr may download or import its audio. Browser navigation is supported. DownloadManager integration must remain disabled unless a source exposes a clearly authorized download mechanism and the user has rights to save the material. No DRM, login, paywall, technical restriction, or hidden-stream bypass is implemented.
