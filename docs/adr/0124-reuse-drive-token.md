# 124. Reuse the Drive token across Workplace calls

Date: 2026-12-17

## Status

Proposed

## Reference

- [#4376](https://github.com/linagora/tmail-flutter/issues/4376) Attachment from Drive
- [ADR-0108](0108-workplace-call-transport.md) holds the Workplace call transport

## Context

- A Workplace call over the bearer token needs a Drive access token from the token exchange.
- The exchange response carries no lifetime, so Mail cannot tell when a token ends.
- Drive refuses a token it no longer accepts: `403` on `POST /intents`, `400` with `WWW-Authenticate: Bearer error="invalid_token"` on its other routes (expired or revoked token).
- The Drive picker, Save to Drive and the oversize upload all send Workplace calls.
- This ADR decides when Mail reuses a token, when it exchanges again, and who may do either.

## Decision

### Reuse

- Mail keeps the last exchanged Drive token in memory, for one Drive server.
- A call over the bearer token takes that token when one exists. It exchanges only when none exists.
- Calls that start while an exchange runs wait for it and share its token.
- The token is never persisted and never renewed with a refresh token.
- Mail does not guess its lifetime: no expiry timer, no age limit, no reading of the token.
- A call over the bridge uses no token.

### Refusal

- A token is stale when Drive refuses it as a token: a `403` from `POST /intents`, or any answer with `WWW-Authenticate: Bearer error="invalid_token"`.
- A `401` means no token was sent. It is not a refusal.
- Mail then drops that token, exchanges once and sends the refused request again once.
- A request refused again after its one re-send fails the call, with no second exchange for it.
- A refusal drops only the token it was sent with.
  When a newer token exists, the caller takes it and exchanges nothing.
- A call of several requests re-sends only the refused request.
  A request Drive already accepted is not sent again.
- Any other error leaves the token in place.

### Ownership

- One component owns the token and applies the two sections above.
- A caller gets a token only for the duration of its call.
  It never reads, stores or drops one.
- A caller whose request is refused asks that component for a new token and re-sends.

### Lifetime of the token

- Sign out clears it.
- An exchange that ends after sign out is not stored. Its own call still gets its token.
- A call for another Drive server exchanges its own token and replaces the stored one.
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

## Sources

- [ADR-0108: Workplace call transport](0108-workplace-call-transport.md)
- [ADR-0107: Workplace OIDC refresh via shared interceptor](0107-workplace-oidc-refresh-via-shared-interceptor.md)
- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
- cozy-stack [model/permission/errors.go](https://github.com/cozy/cozy-stack/blob/master/model/permission/errors.go) and [web/middlewares/permissions.go](https://github.com/cozy/cozy-stack/blob/master/web/middlewares/permissions.go)
