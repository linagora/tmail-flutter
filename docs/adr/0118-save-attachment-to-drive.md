# 118. Save an attachment to Twake Drive

Date: 2026-11-27

## Status

Proposed

## Reference

- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive
- [#4795](https://github.com/linagora/tmail-flutter/issues/4795) ADR - Save to my Drive

## Context

- Mail saves attachments to the user's own Twake Drive, in `/Downloads/Mail`.
- The stack fetches attachment bytes from tmail-backend server to server.
- Mail supplies a short-lived download URL and an attachment reference.
- Mail asks Drive through intents because a direct stack call needs manifest grants
  that were refused in [cozy-twakemail#58](https://github.com/linagora/cozy-twakemail/pull/58).
- Mail discovers Drive services through the Workplace transport in ADR-0108.

## Decision

- Use Drive UPLOAD to save, LOOKUP to resolve saved state, and MOVE to organize.
- Drive owns attachment reference reads and writes through the intents.

### Flow

1. On email open, use one linked-token exchange for all LOOKUP chunks.
   Each reference has type `io.cozy.mails.attachments` and ID
   `<accountId>:<emailId>:<blobId>`.
2. LOOKUP takes `references` and returns `null` or `{ fileId }` per reference, with no size.
   A found file enables "See in Drive" at `<Drive root>/#/file/<fileId>`.
   A `null` entry enables "Save to my Drive".
   A moved file is still found. A trashed file returns null.
3. A Save press adds its files to the email's save queue
   ([ADR-0120](0120-save-all-to-drive.md)). The queue checks LOOKUP before saving
   where LOOKUP is supported. Skip attachments found in Drive.
   A LOOKUP already running for the email is reused.
   If that LOOKUP gives no answer, the queue saves anyway.
   A file already in Drive becomes a numbered copy.
   A size-mismatched attachment is not added to the queue. That press shows
   "Could not confirm the save, check Drive before trying again" and opens See in Drive on that file.
4. Mint a token with `UnauthenticatedBlobAccess/set` for the next blob.
   Build the download URL from the capability's `endpoint` template.
5. Send one UPLOAD with `url`, `folderId: io.cozy.apps/mail`, `name`,
   and `reference`. Drive handles filename collisions with numbered copies.
6. Read `done.document`. Each file ends in one outcome:
   - Saved: `relationships.referenced_by.data` holds the sent reference, and
     `attributes.size` equals `Attachment.size`. Without an attachment size,
     the reference alone decides.
   - Saved without a reference: no reference, and the sizes match.
     It counts as saved in this session. LOOKUP cannot find it later.
     Report it and do not retry automatically.
   - Not confirmed: a size mismatch, no reference with no attachment size,
     a timeout, renderer loss, or app resume.
   - Not saved: UPLOAD `error` or `cancel`.
7. Organize sends MOVE with the IDs of the files saved in that queue run, with or
   without a reference, the Drive tab, the saved folder as the default,
   and `confirmLabel: "Save to"`.

### Rules

- Web inside Cozy Mail uses the bridge. Standalone web and mobile exchange
  the OIDC token for a linked-app token scoped to `@io.cozy.apps/mail`.
- On mobile, `POST /intents?force_session_id=true` returns a Drive URL
  with a `session_code` for login-free page load.
- UPLOAD and LOOKUP run in a headless WebView on mobile and in a hidden iframe
  opened from the intent href on web. MOVE is visible on both.
  Web uses the same gates and preference as mobile.
- Follow ADR-0096 for the handshake: wait for `intent-<id>:ready`, then dispatch the
  data to the intent client origin. Handle `done`, `error`, and `cancel`.
- Every intent message, on web and mobile, goes through one shared intent message
  router. Its owner, lifecycle, origin check and routing are decided in
  [ADR-0119](0119-drive-intent-message-router.md), which amends ADR-0096
  ([#5233](https://github.com/linagora/tmail-flutter/issues/5233)).
- The account holding the attachment supplies the blob and reference accountId.
  The destination remains the user's own Drive, including for team mailboxes.
- Gate the actions, and LOOKUP on email open, on the shown account's blob access
  capability, a known Workplace, and the experimental "Save to Drive" preference
  (off by default).
- Show the preference in Settings > Preferences when the first two gates hold.
- `services: []` means the requested intent is unsupported. Hide its action once it is known.
  Mail learns that UPLOAD is unsupported on the first Save press. That press shows
  "Save to Drive is not available" and hides the Save chip and Save all for the app session.
  LOOKUP runs on email open, so an unsupported LOOKUP hides See in Drive from the start.
  The Save chip stays, idle.
- An invalid reference fails its entire LOOKUP chunk.
- A LOOKUP with no answer leaves its attachments idle, with no automatic retry: a `ready`
  or result timeout, `error`, renderer loss, a failed chunk, or backgrounding.
- Save all, the save queue and its stop rules are in [ADR-0120](0120-save-all-to-drive.md).
- Organize includes only files saved in that queue run. Files that LOOKUP found are not included.

### Errors

| Cause | The user sees |
|---|---|
| Blob token refused | Could not get the attachment, try again |
| Token exchange or intent creation failed | Could not reach Drive, try again |
| UPLOAD source failure or invalid reference | Could not save the attachment |
| UPLOAD quota error (`413`) | Your Drive is full |
| `/intents` still returns `403` after a new exchange | Drive access denied |
| UPLOAD returns `services: []` | Save to Drive is not available |
| Frame load failure, renderer loss, or timeout | Could not confirm the save, check Drive before trying again |
| UPLOAD `done` with no matching reference and a matching size | Saved, but other devices will not show it as saved |
| Stored size differs from the attachment size | Could not confirm the save, check Drive before trying again |
| MOVE launch failure | Could not open Organize, with Retry |
| MOVE cancel | Close Organize |

### UI

- Reveal in order: chip save → saved state → Organize → Save all.
- The attachment chip has idle, checking, saving, and saved states.
  Checking shows while LOOKUP runs for that file and blocks Save.
  A saved file keeps the saved state until a later LOOKUP returns null for it.
  After an unknown outcome, the chip shows checking during a fresh LOOKUP,
  then saved or idle. Without LOOKUP it returns to idle.
- The chip and Save all button are design-system components. They take the
  state and `onSave` and `onOpen` callbacks, with no attachment, Drive or LOOKUP
  types. The app maps UPLOAD and LOOKUP results to the state.
- See in Drive opens `<Drive root>/#/file/<fileId>` with the stored file ID,
  updated by MOVE results: a new tab on web, the Drive app or external browser
  on mobile, behind Drive's own login.
  A mobile browser with no Drive session shows the login page and then Drive's home,
  so the file route is lost. A logged-in browser opens the file route (staging, iPhone
  Safari and an Android browser, no Drive app installed).
  A file deleted since the last LOOKUP opens Drive's not-found page.
- Put "Save all to Drive" in the attachments header ([ADR-0120](0120-save-all-to-drive.md)).
- Show one toast per queue run: "Saved to Twake Drive" on full success,
  or "N saved, M not saved, K not confirmed" with the first failure on partial success.
  A file with an unknown outcome counts as not confirmed, never as not saved.
- A file saved without a reference counts as saved. If the run has any, the toast
  adds "Other devices will not show it as saved" (one file) or "… show them …" (several).
- Offer Organize if any file was saved in that queue run. Show the cause on total failure.
- Design: Figma Teammail 1.1, section `11884:12035`, first three frames
  (left to right): `14482:7806`, `14482:8273`, `14482:8809`.

## Limitations

Measured on a local stack and on staging, with an Android emulator,
an iOS Simulator and a real iPhone. Not proven yet:

- iOS memory over a long queue ([ADR-0120](0120-save-all-to-drive.md)).
- Airplane mode and mobile data.
- Background beyond 60 s on Android, and Android battery limits or a release build.
- Whether a file that failed at app resume landed in Drive.
- The production Drive version.
- The largest attachment that saves within 10 s on production.
- Web, inside Cozy Mail and standalone.
- The linked token lifetime against a long queue ([ADR-0120](0120-save-all-to-drive.md)).
- Session doc expiry and cleanup.
- An unreachable stack on iOS.
- Delegated blob access on the production backend.
- The "See in Drive" URL with a real file ID. The check used a placeholder ID.
- See in Drive with the Drive app installed.
- An abort in the middle of the file body.
- Whether production stack logging records the download URL.

## Consequences

- Wait 20 s for `intent-<id>:ready` on every intent. After dispatch, wait 60 s
  for an UPLOAD result, about four times the slowest measured save (14 s),
  and 30 s per LOOKUP chunk, which took up to 12 s. MOVE has no result timeout.
  Fail early on main-frame load errors.
- Fail the active intent on Android `onRenderProcessGone` or iOS
  `onWebContentProcessDidTerminate`. Allow subsequent intents to run.
- Chunk LOOKUP at 100 references. 101 fails the call. A full chunk took about 12 s.
- Mint each download URL just before UPLOAD. Hold one UPLOAD per blob from
  the mint until the UPLOAD ends, so no later mint ends a URL Drive has not fetched.
- A mint for the same blob from another device or session ends the earlier URL.
  That UPLOAD fails as a source error. Mail cannot coordinate across devices.
- The download URL is not single-use. Anyone holding it can download the blob
  without logging in until it expires after about 300 s, even after UPLOAD is `done`.
- Save files sequentially, with one Drive page load per file: 5.5–14 s per file
  on staging. Parallel UPLOAD gave no gain.
- The stack ends a source download 10 s after it starts, body included
  (cozy-stack `pkg/safehttp/client.go`). This bounds a saved file by the stack-to-backend
  throughput: 14 MB saved on the local stack. A slower attachment fails as a source error
  and nothing is saved. A retry can fail the same way.
- LOOKUP on email open costs one headless page load and one session doc
  per opened email with attachments.
- An app-level store keyed by `<accountId>:<emailId>` holds LOOKUP results
  and running saves for the app session. It is cleared on account switch and logout.
  Reopening the email within 60 s reads it and does not repeat LOOKUP, as Mail React does.
  A later reopen runs LOOKUP again, so changes from other clients show.
- One LOOKUP runs per email at a time, shared by email open and Save presses.
  It is cancelled when no caller waits for it.
- A save writes its result to the store as soon as it ends. A LOOKUP answer
  never overwrites a file that is saving, or that was saved after that LOOKUP started.
- A save keeps running when the user leaves the email. Reopening shows its progress.
- Keep the WebView cookie jar between intents.
  Fresh cookies add about 2.4 s and one session doc per intent.
- iOS freezes the page when the app goes to the background (spike, one real iPhone).
  Its open request is cut about 4 s later, or about 32 s later with `beginBackgroundTask`,
  which expires after about 26 s. Mail requests background time for the UPLOAD in flight.
  That covers a short app switch only. On resume the page reports `done` or `error`.
- On Android the headless WebView kept running for 60 s in the background, also with
  the screen locked, where its timers ran at about half rate (spike, one real phone).
  Mail requests no background time there.
- An UPLOAD cut by backgrounding, a timeout or renderer loss is unknown.
  On resume, or before a retry, keep the chip on checking until 15 s after the UPLOAD
  dispatch (the stack's 10 s download deadline plus a margin). Then run a fresh LOOKUP
  for that file against Drive, skipping the stored result, and store the answer.
- The stack creates the file before Drive writes its reference. A page cut between the
  two leaves a file that LOOKUP cannot find, and a retry makes a numbered copy.
- A size mismatch is a known outcome, so no fresh LOOKUP runs for it.
  The store keeps that file ID, and a LOOKUP hit on it leaves the attachment idle.
  LOOKUP returns no size, so after an app restart that file shows as saved.
  A Save press on that attachment saves nothing. It shows "Could not confirm the save,
  check Drive before trying again" and opens See in Drive on that file.
- The linked token is never refreshed, per ADR-0108. On `403` from `/intents`,
  run one new exchange and retry creation once. This also covers a token
  that expires during a long queue. A second `403` stops the queue.
- A renamed or moved Mail folder leaves the next save to create a new `/Downloads/Mail`.
- Without LOOKUP, saving again after a not-confirmed outcome may create a numbered copy.
- Deployment needs a stack that creates files from a source URL
  ([cozy-stack#4968](https://github.com/cozy/cozy-stack/pull/4968)),
  the blob access extension with Redis, the `/unauthenticatedDownload` route,
  and stack access to that URL. The size check flags an empty file from an older stack.
- UPLOAD references and MOVE labels are provided by
  [Drive #4662](https://github.com/linagora/twake-drive/pull/4662).
- Drive without #4662 saves the file without a reference.
- Saved-state rollout depends on a Drive release with LOOKUP
  ([Drive #4664](https://github.com/linagora/twake-drive/pull/4664), merged) and its deployment.

## Open questions

- Should saves keep targeting the renamed or moved Mail folder?
- Does a move to a Shared Drive preserve the file ID and attachment reference?
- Can See in Drive carry a login-free session, so that a mobile browser without a
  Drive session lands on the file and not on Drive's home?
- On mobile, can See in Drive open the file in the Drive app instead of the browser,
  through an app link / universal link that the Drive app handles, or a Drive intent?

## Sources

- [ADR-0096: Drive intent handshake](0096-postmessage-handshake-for-drive-intent-webview.md)
- [ADR-0108: Workplace call transport](0108-workplace-call-transport.md)
- [ADR-0119: Shared Drive intent message router](0119-drive-intent-message-router.md)
- [ADR-0120: Save all attachments to Twake Drive](0120-save-all-to-drive.md)
- [ADR-0114: Delegated mailbox access](0114-delegated-mailbox-access.md)
- [tmail-backend: Unauthenticated Blob Access](https://github.com/linagora/tmail-backend/blob/master/docs/modules/ROOT/pages/tmail-backend/jmap-extensions/unauthenticatedBlobAccess.adoc)
- [cozy-stack: upload from a source URL](https://github.com/cozy/cozy-stack/pull/4968)
- [Mail manifest grants for reference access, closed: Mail asks Drive through intents](https://github.com/linagora/cozy-twakemail/pull/58)
- [Mail React UPLOAD](https://github.com/Crash--/twake-mail-frontend/pull/1203)
- [Mail React LOOKUP](https://github.com/Crash--/twake-mail-frontend/pull/1205)
