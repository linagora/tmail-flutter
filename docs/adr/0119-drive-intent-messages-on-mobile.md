# 119. Drive intent messages on mobile

Date: 2026-12-09

## Status

Proposed

Amends [ADR-0096](0096-postmessage-handshake-for-drive-intent-webview.md) (section 2, mobile message channel).

## Reference

- [#5233](https://github.com/linagora/tmail-flutter/issues/5233) ADR - Drive intent messages on mobile
- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive

## Context

- Several Drive intents can be open at once: a hidden UPLOAD or LOOKUP, a MOVE dialog.
- Each mobile WebView has its own JS channel, so its messages never mix with another WebView's.
- [ADR-0118](0118-save-attachment-to-drive.md) adds intents that live outside the composer.

## Decision

Each mobile WebView delivers its messages to its own host. Save to Drive is not offered on web.

### Owner and lifecycle

- `DriveIntentHost.open` takes an `onMessage(raw, origin)` callback. The host calls it for every main-frame message of its WebView.
- `DriveIntentProtocol` owns one run: it matches the message `type` against `intent-<id>:`, checks the origin and parses the message with the typed model of ADR-0096.
- The host is closed on any terminal outcome, and with it the WebView. A WebView never outlives its run.
- Leaving the conversation view, account switch and logout cancel the run.

### Origin check

- The intent href comes from the service whose `slug` is `drive`. The stack lists every app declaring the intent, sorted by slug.
- The WebView message listener reports the sender's origin and whether it is the main frame.
  The origin equals the origin of the intent href.
- A `data:` development page has the opaque origin `null`.
- A message with another origin is dropped and logged.

### Mobile WebView security

- In release builds an intent href must be `https`. Other builds also accept `http` for a local Drive stack and a `data:` development page.
  Any other href fails the intent before load.
- A main-frame navigation off the intent origin is cancelled and fails the intent as a page load failure.
- Pages send through a WebView message listener, not a JS handler. Only main-frame messages are delivered.
  Messages from frames inside the Drive page are dropped. A message is delivered only while the main-frame URL is on the intent origin.
- A user script injected at document start maps `window.parent.postMessage` to the listener's object `driveIntentChannel`, so Drive pages keep calling `window.parent.postMessage`.
- Android needs the WebView message listener feature. Without it the intent fails before load.
- Before sending data, the host reads the main-frame URL and fails the intent if it left the intent origin.
  The UPLOAD blob URL is never sent to another origin.
- Intent hrefs, blob URLs and `session_code` are never logged.
- Logout clears the WebView cookies and storage, so the next account never inherits a Drive session.

### Unknown and malformed messages

- A message for another intent id is ignored.
- A late `done` after a timeout never reaches a caller.
- Text that is not JSON, or has no `intent-<id>:` type, is dropped.

### Picker

- On mobile the composer's Drive picker keeps the JS handler of ADR-0096 section 2 and its `targetOrigin` check.
  Its WebView cancels any navigation off the Drive origin and checks the page is on the Drive origin before the ack.
- On web it keeps the window listener of ADR-0096 section 3.

## Consequences

- UPLOAD, LOOKUP and MOVE share one handshake and one origin check.
- Unrelated intents never see each other's messages.

## Sources

- [ADR-0096: Drive intent handshake](0096-postmessage-handshake-for-drive-intent-webview.md)
- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
