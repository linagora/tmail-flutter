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

1. On email open, resolve saved state with LOOKUP ([ADR-0121](0121-drive-lookup-saved-state.md)).
   A found file enables "See in Drive" at `<Drive root>/#/file/<fileId>`.
   A `null` entry enables "Save to my Drive".
2. A Save press adds its files to the email's save queue
   ([ADR-0120](0120-save-all-to-drive.md)). Where LOOKUP is supported, the queue
   checks it first ([ADR-0121](0121-drive-lookup-saved-state.md) freshness). Skip attachments found in Drive.
   If that LOOKUP gives no answer, the queue saves anyway.
   A file already in Drive becomes a numbered copy.
3. Mint a token with `UnauthenticatedBlobAccess/set` for the next blob.
   Build the download URL from the capability's `endpoint` template.
4. Send one UPLOAD with `url`, `folderId: io.cozy.apps/mail`, `name`,
   and `reference`. Drive handles filename collisions with numbered copies.
5. Read `done.document`. Each file ends in one outcome:
   - Saved: `relationships.referenced_by.data` holds the sent reference, and
     `attributes.size` equals `Attachment.size`. Without an attachment size,
     the reference alone decides.
   - Saved without a reference: no reference, and the sizes match.
     It counts as saved until [ADR-0121](0121-drive-lookup-saved-state.md) drops its store entry. LOOKUP cannot find it later.
     Report it and do not retry automatically.
   - Not confirmed: no reference with no attachment size,
     a timeout, renderer loss, app resume, a Stop press, or leaving the conversation view after the data was sent.
   - Not saved: a size mismatch, as in Mail React, UPLOAD `error` or `cancel` while the app stayed in the foreground,
     or a failure before the UPLOAD data was sent, including a Stop press or leaving the view before that.
     An `error` reported on resume is not confirmed.
6. Organize sends MOVE with the IDs of the files saved in that queue run, with or
   without a reference, the Drive tab, the saved folder as the default,
   and `confirmLabel: "Save to"`.

### Rules

- Save to Drive is offered on Android and iOS, not on web. The availability provider
  returns unavailable on web, and the experimental preference is hidden there.
- Mobile exchanges the OIDC token for a linked-app token scoped to
  `@io.cozy.apps/mail`.
- `POST /intents?force_session_id=true` returns a Drive URL
  with a `session_code` for login-free page load.
- UPLOAD and LOOKUP run in a headless WebView. MOVE runs in a visible WebView.
- MOVE runs full screen. Mail shows its own Close until Drive sends `ready`.
  After `ready`, Drive's cross and Cancel close it, and Android Back follows
  Drive's `hideCross` and `showCross`.
- Follow ADR-0096 for the handshake: wait for `intent-<id>:ready`, then dispatch the
  data to the intent client origin. Handle `done`, `error`, and `cancel`.
- Each WebView delivers its intent messages to its own host. Its owner, lifecycle,
  origin check and routing are decided in
  [ADR-0119](0119-drive-intent-messages-on-mobile.md), which amends ADR-0096
  ([#5233](https://github.com/linagora/tmail-flutter/issues/5233)).
- The account holding the attachment supplies the blob and reference accountId.
  The destination remains the user's own Drive, including for team mailboxes.
- Gate the actions, and LOOKUP on email open, on the shown account's blob access
  capability, a known Workplace, and the experimental "Save to Drive" preference
  (off by default).
- Show the preference in Settings > Preferences when the first two gates hold.
- `services: []`, or no service with slug `drive`, means the requested intent is unsupported. Hide its action once it is known.
  Mail learns that UPLOAD is unsupported on the first Save press. That press shows
  "Save to Drive is not available" and hides the Save chip and Save all for that Workplace for the app session.
  An unsupported LOOKUP is handled in [ADR-0121](0121-drive-lookup-saved-state.md).
- Save all, the save queue and its stop rules are in [ADR-0120](0120-save-all-to-drive.md).
- Organize includes only files saved in that queue run. Files that LOOKUP found are not included.

### Errors

| Cause | The user sees |
|---|---|
| Blob token refused | Could not get the attachment, try again |
| Token exchange or intent creation failed | Could not reach Drive, try again |
| UPLOAD source failure, invalid reference or size mismatch | Could not save the attachment |
| UPLOAD quota error (`413`) | Your Drive is full |
| `/intents` still returns `403` after a new exchange | Drive access denied |
| UPLOAD returns `services: []` | Save to Drive is not available |
| Frame load failure, or a `ready` timeout or renderer loss before the data is sent | Could not reach Drive, try again |
| Result timeout or renderer loss after the data is sent | Could not confirm the save, check Drive before trying again |
| UPLOAD `done` with no matching reference and a matching size | Saved, but other devices will not show it as saved |
| Leaving the conversation view during a save | No message. The chips show the outcome when the email shows again |
| MOVE launch failure | Could not open Organize, with Retry |
| MOVE cancel | Close Organize |

### UI

- Reveal in order: chip save → Organize → Save all → saved state, once a Drive release ships LOOKUP.
- The attachment chip has idle, checking, saving, and saved states.
  Checking shows while LOOKUP runs for that file. A Save tapped while checking
  is queued behind that LOOKUP and uploads only if LOOKUP finds no saved file.
  An attachment that is not eligible ([ADR-0120](0120-save-all-to-drive.md)) shows no Save.
  A saved file keeps the saved state until a later LOOKUP returns null for it,
  except a file saved without a reference ([ADR-0121](0121-drive-lookup-saved-state.md)).
  After an unknown outcome, the chip shows checking during a fresh LOOKUP,
  then saved or idle. Without LOOKUP it returns to idle.
- The chip and Save all button are design-system components. They take the
  state and `onSave` and `onOpen` callbacks, with no attachment, Drive or LOOKUP
  types. The app maps UPLOAD and LOOKUP results to the state.
- See in Drive opens `<Drive root>/#/file/<fileId>` with the stored file ID,
  updated by MOVE results: the Drive app or external browser,
  behind Drive's own login.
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
  for an UPLOAD result, about four times the slowest measured save (14 s).
  MOVE has no result timeout. The LOOKUP timeout is in [ADR-0121](0121-drive-lookup-saved-state.md).
  Fail early on main-frame load errors.
- Fail the active intent on Android `onRenderProcessGone` or iOS
  `onWebContentProcessDidTerminate`. Allow subsequent intents to run.
- On iOS, a MOVE page that stops responding after `ready` has no exit until the
  app is closed. A renderer loss still fails the intent and closes it.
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
- Running saves belong to the conversation view: the shown thread when threads are on, else the shown email.
- Leaving that view stops its saves where they are. The UPLOAD in flight is cut and queued files return to idle.
  No toast shows. Collapsing an email inside the thread does not stop its saves.
- Save results live in the app-level store of [ADR-0121](0121-drive-lookup-saved-state.md).
  A save writes its result there as soon as it ends.
- Keep the WebView cookie jar between intents.
  Fresh cookies add about 2.4 s and one session doc per intent.
- iOS freezes the page when the app goes to the background (spike, one real iPhone).
  Its open request is cut about 4 s later, or about 32 s later with `beginBackgroundTask`,
  which expires after about 26 s. Mail requests background time for the UPLOAD in flight.
  That covers a short app switch only. On resume the page reports `done` or `error`.
- On Android the headless WebView kept running for 60 s in the background, also with
  the screen locked, where its timers ran at about half rate (spike, one real phone).
  Mail requests no background time there.
- An UPLOAD cut after its data is sent, by backgrounding, a timeout, renderer loss or leaving the view, is unknown.
  On resume, before a retry, or when the email shows again, a fresh LOOKUP for that file resolves it ([ADR-0121](0121-drive-lookup-saved-state.md)).
- The stack creates the file before Drive writes its reference. A page cut between the
  two leaves a file that LOOKUP cannot find, and a retry makes a numbered copy.
- A size mismatch is stored as not saved and the chip returns to idle. The wrong file stays in Drive with its reference.
  While the email's entry is stored, a LOOKUP that finds that file keeps the chip idle, and a retry saves a numbered copy.
  Once the entry is dropped (5 min, ADR-0121), LOOKUP finds the wrong file and shows it saved.
- The linked token is never refreshed, per ADR-0108. On `403` from `/intents`,
  run one new exchange and retry creation once. This also covers a token
  that expires during a long queue. A second `403` stops the queue.
- Saves do not yet follow a renamed or moved Mail folder, as #4791 requires. This needs a Drive change.
- Without LOOKUP, saving again after a not-confirmed outcome may create a numbered copy.
- Deployment needs a stack that creates files from a source URL
  ([cozy-stack#4968](https://github.com/cozy/cozy-stack/pull/4968)),
  the blob access extension with Redis, the `/unauthenticatedDownload` route,
  and stack access to that URL. The size check flags an empty file from an older stack.
- UPLOAD references and MOVE labels are provided by
  [Drive #4662](https://github.com/linagora/twake-drive/pull/4662).
- Drive without #4662 saves the file without a reference.
- Saved-state rollout is in [ADR-0121](0121-drive-lookup-saved-state.md).

## Open questions

- Does a move to a Shared Drive preserve the file ID and attachment reference?
- Can See in Drive carry a login-free session, so that a mobile browser without a
  Drive session lands on the file and not on Drive's home?
  Drive `OPEN` ([twake-drive#4672](https://github.com/linagora/twake-drive/pull/4672), not merged)
  would answer it, as Mail React does behind a flag.
- On mobile, can See in Drive open the file in the Drive app instead of the browser,
  through an app link / universal link that the Drive app handles, or a Drive intent?

## Sources

- [ADR-0096: Drive intent handshake](0096-postmessage-handshake-for-drive-intent-webview.md)
- [ADR-0108: Workplace call transport](0108-workplace-call-transport.md)
- [ADR-0119: Drive intent messages on mobile](0119-drive-intent-messages-on-mobile.md)
- [ADR-0120: Save all attachments to Twake Drive](0120-save-all-to-drive.md)
- [ADR-0121: Drive LOOKUP and the saved state of attachments](0121-drive-lookup-saved-state.md)
- [ADR-0114: Delegated mailbox access](0114-delegated-mailbox-access.md)
- [tmail-backend: Unauthenticated Blob Access](https://github.com/linagora/tmail-backend/blob/master/docs/modules/ROOT/pages/tmail-backend/jmap-extensions/unauthenticatedBlobAccess.adoc)
- [cozy-stack: upload from a source URL](https://github.com/cozy/cozy-stack/pull/4968)
- [Mail manifest grants for reference access, closed: Mail asks Drive through intents](https://github.com/linagora/cozy-twakemail/pull/58)
- [Mail React UPLOAD](https://github.com/Crash--/twake-mail-frontend/pull/1203)
