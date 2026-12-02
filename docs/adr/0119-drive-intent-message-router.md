# 119. Shared Drive intent message router

Date: 2026-12-02

## Status

Proposed

Amends [ADR-0096](0096-postmessage-handshake-for-drive-intent-webview.md) (web listener, message handler).

## Reference

- [#5233](https://github.com/linagora/tmail-flutter/issues/5233) ADR - Shared Drive intent message router
- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive

## Context

- Several Drive intents can be open at once: the file picker, a hidden UPLOAD or LOOKUP, a MOVE dialog.
- On web, every intent frame posts to the same `window`.
- On mobile, each WebView has its own JS channel.
- ADR-0096 gives the picker its own `window` listener, registered by the composer.
- [ADR-0118](0118-save-attachment-to-drive.md) adds intents that live outside the composer.

## Decision

One router receives every Drive intent message, on web and on mobile.

### Owner and lifecycle

- `DriveIntentMessageRouter` lives in the `workplace` module. The app has one instance.
- On web it is the only `message` listener for Drive intents. Other listeners, such as the rich-text editor's, are untouched.
- The web listener attaches when the first route registers and detaches when the last route leaves.
- On mobile, the `driveIntentMessage` JS handler of every WebView calls the router.
- The router holds no intent state beyond its routes. Account switch and logout cancel the callers, and the callers remove their routes.

### Routing

- A route is keyed by the intent ID. A message belongs to a route when its `type` starts with `intent-<id>:`.
- A caller registers its route before its frame or WebView loads the intent href, so an early `ready` is never missed.
- A route is removed on any terminal outcome: `done`, `error`, `cancel`, a timeout, renderer loss, a cancel by the caller, or dispose.
- Registering an ID that is already routed is a programming error and throws.
- The route owner parses its messages with the typed message model of ADR-0096.

### Origin check

- Each route carries its own origin rule.
- Web: the browser-stamped origin equals the origin of the intent href.
- Mobile: the origin sent by the shim equals the origin of the intent href or the intent client.
- A `data:` development page has the opaque origin `null` and sends `*`.
- A message with another origin is dropped and logged.

### Unknown and malformed messages

- A message with no route is dropped with a debug log: unknown, cancelled, or timed-out intent.
- A late `done` after a timeout never reaches a caller.
- Text that is not JSON, or has no `intent-<id>:` type, is dropped.
- A message for a routed intent that its owner cannot parse fails that intent.

### Picker

- The picker modal registers a route on the router. It owns no `window` listener.
- The composer registers no listener at open. ADR-0096 section 3 no longer applies.

## Consequences

- One listener serves any number of concurrent intents. Unrelated intents never see each other's messages.
- The picker, UPLOAD, LOOKUP and MOVE share one handshake and one origin check.
- The picker refactor and the new intents depend on this router, and a characterization of today's behavior comes first.

## Sources

- [ADR-0096: Drive intent handshake](0096-postmessage-handshake-for-drive-intent-webview.md)
- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
