# 119. Shared Drive intent message router

Date: 2026-12-02

## Status

Proposed

Amends [ADR-0096](0096-postmessage-handshake-for-drive-intent-webview.md) (web listener, message handler, mobile message channel).

## Reference

- [#5233](https://github.com/linagora/tmail-flutter/issues/5233) ADR - Shared Drive intent message router
- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive

## Context

- Several Drive intents can be open at once: the file picker, a hidden UPLOAD or LOOKUP, a MOVE dialog.
- On web, every intent frame posts to the same `window`.
- On mobile, each WebView has its own JS channel.
- Today the picker modal adds its own `window` `message` listener in `initState`
  (`drive_intent_web_view_modal_web.dart`) and removes it in `dispose`.
  ADR-0096 section 3's `DrivePickerWebStateMixin` does not exist in the code.
- [ADR-0118](0118-save-attachment-to-drive.md) adds intents that live outside the composer.

## Decision

One router receives every Drive intent message, on web and on mobile.

### Owner and lifecycle

- `DriveIntentMessageRouter` lives in the `workplace` module. `DriveIntentMessageRouter.instance` is the app's one instance.
- The web listener sits behind a conditional import (`drive_intent_window_source_web.dart`, a stub elsewhere).
  Mobile has no window listener.
- Tests build a router with a fake window source and inject it into the callers.
- On web it is the only `message` listener for Drive intents. Other listeners, such as the rich-text editor's, are untouched.
- The web listener attaches when the first route registers and detaches when the last route leaves.
- On mobile, the `driveIntentChannel` message listener of every WebView calls the router.
- The router holds no intent state beyond its routes. Leaving the conversation view, account switch and logout cancel the callers, and the callers remove their routes.

### API

- `register(DriveIntentRoute(intentId, acceptsOrigin, acceptsSource, onMessage))` returns a handle.
  `handle.cancel()` removes the route and is safe to call on every terminal path.
- The caller owns removal. It cancels the handle and destroys the frame or WebView in the same step,
  on any terminal outcome and on dispose. A frame never outlives its route.
- A handler that throws is caught and logged by the router. Other routes are unaffected.
- The two callers, the background intent run and the picker modal, register in the same method
  that then loads the href.

### Routing

- A route is keyed by the intent ID. A message belongs to a route when its `type` starts with `intent-<id>:`.
- Each route is bound to its own frame. On web, the event `source` must be the route's iframe
  `contentWindow`. On mobile, each WebView's handler passes itself and the route accepts only
  its own WebView. The message `type` alone never selects the sender.
- The picker can recreate its iframe while it loads. Its route then follows the current iframe:
  the new iframe's `ready` is accepted, and messages from the replaced iframe are dropped.
- A caller registers its route before its frame or WebView loads the intent href, so an early `ready` is never missed.
- A route is removed on any terminal outcome: `done`, `error`, `cancel`, a timeout, renderer loss, a cancel by the caller, or dispose. The frame or WebView is destroyed at the same time.
- Registering an ID that is already routed is a programming error and throws.
- The route owner parses its messages with the typed message model of ADR-0096.

### Origin check

- The intent href comes from the service whose `slug` is `drive`. The stack lists every app declaring the intent, sorted by slug.
- Each route carries its own origin rule.
- Web: the browser-stamped origin equals the origin of the intent href.
- Mobile: the WebView message listener reports the sender's origin and whether it is the main frame.
  The origin equals the origin of the intent href.
- A `data:` development page has the opaque origin `null`.
- A message with another origin is dropped and logged.

### Mobile WebView security

- In release builds an intent href must be `https`. Other builds also accept `http` for a local Drive stack and a `data:` development page.
  Any other href fails the intent before load.
- A main-frame navigation off the intent origin is cancelled and fails the intent as a page load failure.
- Pages send through a WebView message listener, not a JS handler. Only main-frame messages are routed.
  Messages from frames inside the Drive page are dropped. A message is routed only while the main-frame URL is on the intent origin.
- Android needs the WebView message listener feature. Without it the intent fails before load.
- Before sending data, the host reads the main-frame URL and fails the intent if it left the intent origin.
  The UPLOAD blob URL is never sent to another origin.
- Intent hrefs, blob URLs and `session_code` are never logged.
- Logout clears the WebView cookies and storage, so the next account never inherits a Drive session.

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
- The picker moves off the `driveIntentMessage` JS handler, so on an Android WebView without the message listener feature it fails before load, where it works today.

## Sources

- [ADR-0096: Drive intent handshake](0096-postmessage-handshake-for-drive-intent-webview.md)
- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
