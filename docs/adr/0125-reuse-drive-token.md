# 125. Reuse the Drive token across Workplace calls

Date: 2026-12-17

## Status

Proposed

Amends [ADR-0108](0108-workplace-call-transport.md) (Drive token lifetime, the call sketch, Consequences), [ADR-0118](0118-save-attachment-to-drive.md) and [ADR-0120](0120-save-all-to-drive.md) (the one new exchange on `403`).

## Reference

- [#4376](https://github.com/linagora/tmail-flutter/issues/4376) Attachment from Drive
- [ADR-0108](0108-workplace-call-transport.md) holds the Workplace call transport
- [ADR-0124](0124-session-end-registry.md) holds the session-end registry

## Context

- A Workplace call over the bearer token needs a Drive access token from the token exchange.
- The exchange response carries no lifetime, so Mail cannot tell when a token ends.
- Drive refuses a token it no longer accepts: `403` on `POST /intents`, `400` with error `Expired token` or `Invalid JWT token` on its other routes.
  Only an expired token also gets `WWW-Authenticate: Bearer error="invalid_token"`, and the browser hides that header (cozy-stack exposes none).
- The Drive picker, Save to Drive and the oversize upload all send Workplace calls.
- This ADR decides when Mail reuses a token, when it exchanges again, and who may do either.

## Decision

### Reuse

- Mail keeps the last exchanged Drive token in memory, for one Drive server.
- The server is the call's `platformUrl`, compared by origin.
- The stored server is the server of the first bearer call after the token is cleared.
- A call for the stored server takes the stored token when one exists. It exchanges only when none exists.
- One exchange for the stored server runs at a time, as one shared `Future`.
  A call for the stored server that starts while it runs waits for it and shares its token.
  A request whose refused token was dropped waits for it too.
- Waiters keep waiting while that exchange runs its own OIDC refresh retry in the same generation. When it fails, they all fail.
- A call for any other server runs its own exchange. It stores nothing and waits for nothing.
- The token is never persisted and never renewed with a refresh token.
- Mail does not guess its lifetime: no expiry timer, no age limit, no reading of the token.
- A call over the bridge uses no token. On web, a `bearerReplay` call that falls back from the bridge
  and the oversize upload (`BridgePolicy.never`) use and fill the stored token.

### Refusal

- A token is stale when Drive refuses it as a token: a `403` from `POST /intents`, or a `400` whose error is `Expired token` or `Invalid JWT token`.
- A `401` means no token was sent. It is not a refusal.
- Mail then drops that token, exchanges once and sends the refused request again once.
- A request refused again after its one re-send fails the call, with no second exchange for it.
- A refusal drops only the token it was sent with.
  When a newer token exists, the caller takes it and exchanges nothing.
- Only the refused request is sent again. An earlier request of the call that Drive accepted,
  such as the upload before its share link, is not sent again.
- A connection dropped with no answer is not a refusal. The request fails and the token stays.
- Any other error leaves the token in place.
- The oversize upload sends `GET /settings/capabilities` before each file.
  A large body can lose its refusal with the connection, so a stale token is refused on a small request.

### Ownership

- `WorkplaceAccessModeRunner` (package `workplace`) owns the token. Its one keepAlive provider,
  `workplaceAccessModeRunnerProvider`, serves every caller.
- The runner holds one token, its server, one exchange `Future` and a generation number.
- A bearer call gets a `BearerTokenAccessMode` that carries a lease: the token, its generation,
  and a renew callback into the runner. Renew updates the lease, so the call's later requests send the new token.
- `WorkplaceRequestExecutor` detects a refusal, calls the lease's renew and re-sends that one request.
  A request carries its body as a factory, so the re-send opens a fresh stream.
  Callers of `run` never see a token or a refusal.
- A `WorkplaceRequestRoute` declares whether a `403` is a refusal. Only `POST /intents` does.
  A `403` on any other route is a real permission denial and is not renewed.
- The executor sends `Accept: application/json` and matches the `error` field of a `400` body.
- Renew drops the stored token only when it equals the refused one, then exchanges.
  When a newer token is stored, renew returns it and exchanges nothing.
- A lease for another server renews by its own exchange, which is not stored.
- Renew fails the call for a lease whose generation is older than the runner's.
  A call from an ended session never gets a token of the next session, nor an exchange under it.
  The executor checks the lease's generation before each request and fails the call when it is older, so an ended session sends no further request with its token.
- Only the executor renews. Every Workplace call goes through `run`,
  `drive_lookup_session_notifier.dart` and `drive_save_session_notifier.dart` included.
  `DriveIntentClient` and `DriveIntentCreator` receive the call's `WorkplaceAccessMode`, with no way to renew it.
  `DriveIntentCreator` turns a `403` from `POST /intents` that is refused again after its re-send into `WorkplaceIntentForbiddenException`.

### Lifetime of the token

- Every session end clears it: sign out, a forced logout, a switch to another account.
  A `DriveTokenSessionTeardown` in stage `storage`, registered in `SessionEndBindings` after `CredentialsSessionTeardown`,
  calls the runner's `clearDriveToken()`. The OIDC token is dropped first, so an exchange that starts after the clear finds no id token.
- Clearing bumps the generation and drops the running exchange. A call that starts after it never joins an older exchange.
- An exchange keeps the generation it started under. It compares it after every await:
  before it reads or refreshes the OIDC token, after the refresh returns, and before it stores.
  When the generation changed, it stops: no further OIDC read or exchange, nothing stored, and every call waiting on it fails.
- An OIDC refresh does not clear it.
- A failed exchange stores nothing. The next call exchanges again.

### Logging

- Log that a stored token was refused, the status and that a new exchange ran.
- Never log the token.

## Consequences

- A session costs one exchange until Drive refuses its token.
- A stale token costs one refused request and one exchange.
- A token revoked by Drive is found when it is next used.
- Calls that wait on one exchange fail together when it fails.
- Every bearer call shares the token. A call cannot ask for its own.
- A session whose Workplace FQDN changes after its first bearer call keeps the first server stored.
  Every call to the new server runs its own exchange until the session ends.
- A refused upload is sent again whole, so its body costs twice.
- Each oversize file costs one more small request.
- A call still running when its session ends fails at its next request, or when the exchange it waits on ends.

## Sources

- [ADR-0108: Workplace call transport](0108-workplace-call-transport.md)
- [ADR-0107: Workplace OIDC refresh via shared interceptor](0107-workplace-oidc-refresh-via-shared-interceptor.md)
- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
- [ADR-0124: Session-end registry](0124-session-end-registry.md)
- cozy-stack [model/permission/errors.go](https://github.com/cozy/cozy-stack/blob/master/model/permission/errors.go) and [web/middlewares/permissions.go](https://github.com/cozy/cozy-stack/blob/master/web/middlewares/permissions.go) and [web/middlewares/cors.go](https://github.com/cozy/cozy-stack/blob/master/web/middlewares/cors.go)
