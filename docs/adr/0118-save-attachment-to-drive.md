# 118. Save an attachment to Twake Drive

Date: 2026-11-27

## Status

Proposed

## Reference

- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive
- [#4795](https://github.com/linagora/tmail-flutter/issues/4795) ADR - Save to my Drive

## Context

- A user saves an email attachment to their own Twake Drive.
- The file lands in `/Downloads/Mail`, which the stack finds through `io.cozy.apps/mail`, and the user can move it afterwards.
  If the user renames or moves that folder, the stack creates a new `Mail` folder on the next save.
- The bytes never pass through the device.
- tmail-backend gives a short-lived download URL for a blob.
- cozy-stack can fetch a file from a URL into a folder.
- Web and mobile call Drive through the Workplace transport of [ADR-0108](0108-workplace-call-transport.md).

## Decision

### Flow

- Token: `UnauthenticatedBlobAccess/set` for the blob gives a token.
  The capability `endpoint` template turns it into the download URL.
- Save: `POST /files/io.cozy.apps%2Fmail?Type=file&Name=<name>&SourceURL=<url>` on the user's stack.
  The stack downloads the file from tmail-backend, server to server.
  The stack answers 409 when the name is taken.
  The app then retries with the next free number, for example `report (1).pdf`; a conflict met again on a retry is retried the same way.
- Reference: a second call after the save, `POST /files/:id/relationships/referenced_by`, adds `io.cozy.mails.attachments` `<accountId>:<emailId>:<blobId>` to the stored file.
- Organize: the Drive MOVE intent, opened on the folder of the saved file, with the button label "Save to".
- Saved state: when an email opens, the app lists the references of each attachment, then reads each listed file in order.
  The first file out of the Drive trash shows "See in Drive", otherwise "Save to my Drive".
  A file the app cannot read counts as gone.
- The read costs one Drive token exchange for all the attachments of the email.
  Then it costs one reference list per attachment and one file read per listed file, at most four attachments at a time.
  The result is kept for 60 s per email.
  A save press makes its own exchange and never uses the one of the read.
- "See in Drive" opens the file in Drive, at `<Drive root>/#/file/<fileId>`, not its folder.

### Rules

- Files save one at a time.
- One press asks the tokens of all its files together, in a list of blob ids, and gets a map of blob id to a download URL or to the reason it was refused.
  The list is split at the server's `maxObjectsInSet`, and at most `maxCallsInRequest` parts go in one request.
  A blob the server refuses fails that file only.
- A new token for a blob ends the previous one for that blob, and a press asks each blob once.
  A token with less than 30 s left is renewed just before its file is saved, because a long batch outlasts the 300 s of a token.
- Each press runs the whole chain, whatever the time between presses: Drive token exchange, blob tokens, then the saves.
- Save all skips files already saved or saving and goes on after a failed file.
  It stops on "Your Drive is full" and "Drive access denied".
  When no file is left to save, the button is hidden and a press does nothing, with no toast.
- Organize moves the files that press saved and confirmed.
  A failed or unconfirmed file is never moved.
- The actions show when three gates hold:
  the shown account supports the capability, the Workplace is known,
  and the user turned on the experimental "Save to Drive" preference (off by default).
  The preference itself shows in Settings > Preferences only where the first two hold.
- The shown account owns the blob.
  The token request and the reference use its `accountId`.
  The destination is always the user's own Drive.
  A team mailbox follows the account that holds it.
- The save is confirmed when the stack answers 201 and the stored size equals the attachment size.
  An attachment without a size is confirmed by the 201 alone.
- An error answer from the stack means nothing was saved.
- A 201 with another size, or no answer from the stack (connection lost, app left mid-save), is "unconfirmed": the file may be in Drive.
- An unconfirmed save is never retried by the app.
- After an unconfirmed save the chip shows "Save to my Drive" again.
  A new save then stores a numbered copy, never a name conflict error.
- Web inside the Cozy Mail app uses the bridge without replaying on the bearer token.
  Standalone web and mobile use the bearer token, one exchange per batch.
- A failed reference write does not fail the save.
  The chip shows saved in this session; after a reload the attachment shows "Save to my Drive".
- A failed reference read shows "Save to my Drive".

### Errors

| Cause | The user sees |
|---|---|
| Capability missing | no action shown |
| Token refused for the blob | Could not get the attachment, try again |
| Drive token exchange failed, no network before the stack call | Could not reach Drive, try again |
| Stack could not fetch the URL, including the 10 s limit | Could not save the attachment to Drive |
| No answer from the stack, size mismatch | Could not confirm the save, check Drive before trying again |
| Drive full | Your Drive is full |
| Drive refused the write | Drive access denied |
| Organize could not open | error with Retry |

### UI

- A compact chip per attachment with three states: save, saving, saved.
- "Save all to Drive" in the attachments header.
- One toast per save, in the success green of the design, with "Organize" and a close button:
  "Saved to Twake Drive" when every file is saved, "N saved, M not saved" with the first failure's cause when some fail.
  When nothing is saved, the error toast of that cause, without "Organize".
- Design: Figma Teammail 1.1, node `11884:12035`, first three frames.

### Why a direct stack call

- Drive's own intents (UPLOAD to save, LOOKUP to read the saved state) run in a Drive web page.
  On mobile that page loads in a WebView.
  The workplace calls send `force_session_id=true`, so `POST /intents` returns a Drive link with a `session_code` and the WebView opens it with no Drive login.
  Measured on the iOS Simulator against the local stack: about 1.3 s from the `session_code` to the first Drive calls, about 0.3 s on a reopen in the same run, about 0.35 s after an app relaunch, which also mints a new Drive session.
- Saving is one HTTP call from the app, with no WebView and no Drive page load, so the same code runs on web and mobile.
- One press on "Save all" for n files costs one token exchange, one token request, then n saves and n reference writes.
  The UPLOAD intent takes one file per intent and loads the Drive page each time ([upload intent](https://github.com/linagora/twake-drive/blob/main/docs/upload-intent.md)).
- Name conflicts, quota and size are plain HTTP answers (409, 413, 422, 502, a `size` the app compares), checked on the local stack.
- The calls are request descriptions of the Workplace transport (ADR-0108), tested with a fake executor, with no `postMessage` shim.
- Mail React saves through the UPLOAD intent and reads through the LOOKUP intent ([twake-mail-frontend#1203](https://github.com/Crash--/twake-mail-frontend/pull/1203), [#1205](https://github.com/Crash--/twake-mail-frontend/pull/1205)).
  Its decision of 2026-11-27 expects Flutter to follow the intents later.
  This ADR needs the confirmation of the Mail owners to take the direct call.

## Consequences

- Saving needs no intent frame; only Organize uses one.
- The `mail` token reads a file only while it sits in the Mail folder.
  A file moved out by Organize, or trashed, answers 403 (checked on the local stack).
  The chip stays saved in the session; after a reload it shows "Save to my Drive" and a new save stores a numbered copy.
  The LOOKUP intent does not have this limit, because Drive holds the rights.
- Deployment needs the blob access extension with Redis, a route for `/unauthenticatedDownload`,
  and a stack that can reach that URL and supports `SourceURL`.
- The stack limits a download to 10 s, which bounds the size of a saved file; a slower download fails and nothing is saved.
- The `mail` app manifest needs files `PATCH` on its `referenced_by io.cozy.apps/mail` rule to write the reference, and `GET` on `io.cozy.mails.attachments` to read it (checked on the local stack).
- The token request returns no `validUntil` on tmail-backend 1.0.20; the app counts the `tokenTtlInSeconds` of the capability from the request.

## Open questions

- #4791 asks to keep saving into a renamed or moved `Mail` folder.
  The stack drops the folder reference on rename or move, so this needs a stack change or a product decision.
- Whether the app can keep reading a file Organize moved out of Mail, or the read moves to Drive's LOOKUP intent.
  A move to a Shared Drive may also change the file id; this is checked with the same run.
- Whether the Mail owners accept the direct call over the intents of Mail React (see "Why a direct stack call").
- The token the app gets from `/auth/token_exchange` is a linked-app token for `mail` (registry 1.11.0).
  It has files `GET`,`POST` on `referenced_by io.cozy.apps/mail` and no `PATCH` or `io.cozy.mails.attachments` grant, so the reference write and read answer 403 until the manifest grants them (checked on the local stack).
- Whether the server issues a token for a delegated `accountId`, and whether it lists the capability per account.
  Both are checked on the real backend; the app handles every outcome.

## Sources

- [ADR-0108: Workplace call transport](0108-workplace-call-transport.md)
- [ADR-0114: Delegated mailbox access](0114-delegated-mailbox-access.md)
- [tmail-backend: Unauthenticated Blob Access](https://github.com/linagora/tmail-backend/blob/master/docs/modules/ROOT/pages/tmail-backend/jmap-extensions/unauthenticatedBlobAccess.adoc)
- [cozy-stack: upload from a source URL](https://github.com/linagora/cozy-stack/pull/4968)
- [Twake Drive: reference and label on intents](https://github.com/linagora/twake-drive/pull/4662) (merged)
- [Twake Drive: LOOKUP intent](https://github.com/linagora/twake-drive/pull/4664) (open)
- [Twake Mail React: save to Drive](https://github.com/Crash--/twake-mail-frontend/pull/1203) and [saved state](https://github.com/Crash--/twake-mail-frontend/pull/1205)
