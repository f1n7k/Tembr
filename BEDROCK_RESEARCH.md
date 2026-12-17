# Bedrock-API: feasibility notes for Tembr

Repository reviewed: https://github.com/feralbureau/bedrock-api

## What the repository currently provides

Bedrock is a Go server, not an iOS SDK. Its documented topology is a gRPC service on `localhost:50052` plus an HTTP streaming proxy on `localhost:8080`. Provider adapters cover Spotify, SoundCloud, Deezer and YouTube Music; the resolver can bridge non-streamable catalog entries to playable SoundCloud results. Its README documents PostgreSQL 13+, Go 1.25+, JWT authentication, database migrations, and a required `DATABASE_URL` and `JWT_SECRET`. Spotify credentials and SoundCloud client IDs are optional provider configuration; YouTube cookies are optional and should not be imported from another user's session.

## Why it is not embedded in this iOS build

The project is a long-running backend service with a database, migrations, gRPC listeners, an HTTP proxy, environment-based credentials, and provider-specific server dependencies. Simply compiling a Go executable into an iOS app would not provide PostgreSQL, launch-daemon behavior, or a supported background server lifecycle. iOS may suspend the app, and a loopback server would only be reachable while the app is active. Replacing PostgreSQL with SQLite would require a deliberate port of the repository's persistence layer and tests; it is not a drop-in configuration switch.

A native Swift port is possible in principle, but it would be a separate provider/resolver implementation, not a mechanical wrapper around the full server. It must preserve each provider's terms, auth requirements, rate limits, and stream permissions. The current Tembr project does not contain Bedrock protobuf definitions, generated gRPC clients, a Bedrock server binary, or a verified HTTP search API contract. Therefore this archive does not claim Bedrock integration.

## Recommended next integration path

1. First run Bedrock on a developer-controlled machine or VPS and verify its current gRPC/proxy contracts against the exact repository revision.
2. Add a dedicated Swift client using generated protobuf types, plus an HTTP proxy URL for stream playback.
3. Keep Bedrock optional and retain existing direct providers as fallback.
4. Only investigate an on-device Go build after a prototype proves the server can run without PostgreSQL (or after a tested SQLite port), and after lifecycle, memory, networking, and licensing review.

No third-party cookies, private accounts, DRM circumvention, or protected audio extraction are part of this recommendation.
