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
- Mail discovers Drive services through the Workplace transport in ADR-0108.

## Decision

- Use Drive UPLOAD to save, LOOKUP to resolve saved state, and MOVE to organize.
- Drive owns attachment reference reads and writes through the intents.

### Flow

1. On email open, use one linked-token exchange for all LOOKUP chunks.
   Each reference has type `io.cozy.mails.attachments` and ID
   `<accountId>:<emailId>:<blobId>`.
2. LOOKUP takes `references` and returns `null` or file metadata per reference.
   A found file enables "See in Drive" at `<Drive root>/#/file/<fileId>`.
   A `null` entry enables "Save to my Drive".
3. Each Save press starts its own Workplace session flow and checks LOOKUP
   before saving where LOOKUP is supported. Skip attachments found in Drive.
4. Mint a token with `UnauthenticatedBlobAccess/set` for the next blob.
   Build the download URL from the capability's `endpoint` template.
5. Send one UPLOAD with `url`, `folderId: io.cozy.apps/mail`, `name`,
   and `reference`. Drive handles filename collisions with numbered copies.
6. Read `done.document.relationships.referenced_by.data`.
   A matching reference confirms saved state. An empty list means the file
   was saved without a reference. Report that outcome and avoid auto-retry.
7. Organize sends MOVE with the confirmed local file IDs, the Drive tab,
   the saved folder as the default, and `confirmLabel: "Save to"`.

### Rules

- Web inside Cozy Mail uses the bridge. Standalone web and mobile exchange
  the OIDC token for a linked-app token scoped to `@io.cozy.apps/mail`.
- On mobile, `POST /intents?force_session_id=true` returns a Drive URL
  with a `session_code` for login-free page load.
- UPLOAD and LOOKUP use a headless WebView on mobile. MOVE uses a visible one.
- Follow ADR-0096: wait for `intent-<id>:ready`, then dispatch the data
  to the intent client origin. Handle `done`, `error`, and `cancel`.
- The account holding the attachment supplies the blob and reference accountId.
  The destination remains the user's own Drive, including for team mailboxes.
- Gate the actions on the shown account's blob access capability, a known
  Workplace, and the experimental "Save to Drive" preference (off by default).
- Show the preference in Settings > Preferences when the first two gates hold.
- `services: []` means the requested intent is unsupported. Hide its action.
  If LOOKUP is unavailable, hide saved-state controls. The initial Save chip
  can use supported UPLOAD. If UPLOAD is unavailable, hide the Save chip.
- An invalid reference fails its entire LOOKUP chunk.
  A failed chunk leaves saved state unknown for its attachments.
- Save all skips saved or in-progress files and continues after file failures.
  Stop the batch on full Drive, access denied, or unsupported UPLOAD.
- Hide Save all when no file is eligible. An empty batch does nothing.
- Organize includes the files whose UPLOAD returned `done` in that press,
  with or without a reference.

### Errors

| Cause | The user sees |
|---|---|
| Blob token refused | Could not get the attachment, try again |
| Token exchange or intent creation failed | Could not reach Drive, try again |
| UPLOAD source failure or invalid reference | Could not save the attachment |
| UPLOAD quota error (`413`) | Your Drive is full |
| `/intents` still returns `403` after refresh | Drive access denied |
| Frame load failure, renderer loss, or timeout | Could not confirm the save, check Drive before trying again |
| UPLOAD `done` with no matching reference | File saved, but saved state could not be confirmed |
| MOVE launch failure | Could not open Organize, with Retry |
| MOVE cancel | Close Organize |

### UI

- Reveal in order: chip save → saved state → Organize → Save all.
- The attachment chip has save, saving, and saved states.
- Put "Save all to Drive" in the attachments header.
- Show one toast per press: "Saved to Twake Drive" on full success,
  or "N saved, M not saved" with the first failure on partial success.
- Offer Organize if any file was confirmed. Show the cause on total failure.
- Design: Figma Teammail 1.1, section `11884:12035`, first three frames
  (left to right): `14482:7806`, `14482:8273`, `14482:8809`.

## Limitations

- Run IDs (V1–V23) name the verification runs behind each row.
- Local and staging mobile runs used an Android emulator or iOS Simulator.
- Staging results describe that environment. A dash means no run date.

| Claim | Run | Result | Date |
|---|---|---|---|
| Headless execution | V1 local, both | Intent ran without a visible window | 2026-11-30..12-01 |
| Login-free mobile session | V2 local and staging, both | Cookie set without a login page | 2026-11-30..12-01 |
| Per-file latency | V3 local, both | 30-file runs: 2.2–4.5 s per file | 2026-11-30..12-01 |
| Per-file latency on staging Wi-Fi | V3 staging, both | 5.5–9.4 s per file | 2026-11-30..12-01 |
| Parallel UPLOAD | V3 local iOS | Three in parallel gave no gain in the run | 2026-11-30..12-01 |
| Filename collision | V4 local, both | Drive saved a numbered copy | 2026-11-30..12-01 |
| Source error | V5 local Android | Source 401 surfaced as intent status 502 | 2026-11-30..12-01 |
| Quota error | V5 local Android | Intent returned status 413 | 2026-11-30..12-01 |
| Invalid LOOKUP reference | V5 local Android | Whole call failed with `Unsupported reference` | 2026-11-30..12-01 |
| Stack stalled during page load | V5x local Android | No error event or intent result | 2026-11-30..12-01 |
| Connection refused during page load | V5x local Android | Frame error but no intent result | 2026-11-30..12-01 |
| Close before `done` | V6 local fast/stalled runs | No file or reference found | 2026-11-30..12-01 |
| Reference write denied | V7 local Android | `done`, file saved, LOOKUP null | 2026-11-30..12-01 |
| LOOKUP batch size | V8 local Android | 100 refs took 11.7 s. 101 failed | 2026-11-30..12-01 |
| LOOKUP after move | V8 local Android | File still found | 2026-11-30..12-01 |
| LOOKUP after trash | V8 local Android | Returned null | 2026-11-30..12-01 |
| LOOKUP on Drive 1.110.0 | V9 local, both | Returned `services: []` | 2026-11-30..12-01 |
| UPLOAD on Drive 1.110.0 | V9 local, both | File saved without a reference | 2026-11-30..12-01 |
| Background UPLOAD | V10 local, both | Completed. Page load took 4–8.6 s vs 1–2.6 s | 2026-11-30..12-01 |
| Renderer crash | V11 local, both | App survived. Upload failed. Next intent worked | 2026-11-30..12-01 |
| Android memory | V12 local Android, 100 files | PSS rose about 22 MB. No leak signal in the run | 2026-11-30..12-01 |
| Session cost with fresh cookies | V13 local Android | About 2.4 s and one session doc extra per intent | 2026-11-30..12-01 |
| Blob token lifetime | V14 local | Valid at 290 s, expired at 310 s | 2026-11-30..12-01 |
| Overlapping mints for one blob | V15 local | First URL returned 401 at 30 s | 2026-11-30..12-01 |
| Drive app absent | V16 local Android | UPLOAD returned `services: []` | 2026-11-30..12-01 |
| Mail folder renamed | V17 local Android | Next UPLOAD created a new `/Downloads/Mail` | 2026-11-30..12-01 |
| MOVE confirm and cancel | V18 local Android | Confirm moved the file. Cancel left it in place | 2026-11-30..12-01 |
| Linked token from the app | V19 staging, both | Login-free UPLOAD reached `done` | 2026-11-30..12-01 |
| Repeat save | V20 local | Both files carried the reference. LOOKUP found the first | 2026-11-30..12-01 |
| Invalid UPLOAD reference | V21 local Android | Intent failed without a status. No file saved | 2026-11-30..12-01 |
| Expired linked token | V22 local | `/intents` returned 403 | 2026-11-30..12-01 |
| UPLOAD reference on staging | V23 staging, both | Reference in `done.document.relationships.referenced_by.data` | 2026-11-30..12-01 |
| LOOKUP on staging | V23 staging, both | `services: []` in 1.1–2.4 s | 2026-11-30..12-01 |
| iOS memory | V12 | Unproven | — |
| Airplane mode | V5x | Unproven | — |
| Mobile data | V3 | Unproven | — |
| Real-device background UPLOAD | V10 | Unproven | — |
| Production Drive version | V9 | Unproven | — |
| Web (Cozy Mail bridge, standalone web) | — | Unproven | — |
| First save creates `/Downloads/Mail` with parents | V17 | Unproven | — |
| Linked token lifetime against a long Save all | V22 | Unproven | — |
| Session doc expiry and cleanup | V13 | Unproven | — |
| Unreachable stack on iOS | V5x | Unproven | — |
| "See in Drive" URL `<Drive root>/#/file/<fileId>` | — | Unproven | — |
| Mid-body abort | V6 | Unproven | — |

## Consequences

- Set a caller timeout for every intent. Fail early on main-frame load errors.
- Fail the active intent on Android `onRenderProcessGone` or iOS
  `onWebContentProcessDidTerminate`. Allow subsequent intents to run.
- Chunk LOOKUP at 100 references. A full chunk took about 12 s in the local run.
- Mint each download URL just before UPLOAD. Allow one mint per blob at a time.
- Save files sequentially, with one Drive page load per file.
- Keep the WebView cookie jar between intents.
- On `403` from `/intents`, refresh the linked token once and retry creation.
- A renamed Mail folder leaves the next save to create a new `/Downloads/Mail`.
- Deployment needs the blob access extension with Redis,
  the `/unauthenticatedDownload` route, and stack access to that URL.
- UPLOAD references and MOVE labels are provided by
  [Drive #4662](https://github.com/linagora/twake-drive/pull/4662).
- Saved-state rollout depends on deployment of
  [Drive #4664](https://github.com/linagora/twake-drive/pull/4664).

## Open questions

- Should saves keep targeting the renamed Mail folder?
- Does a move to a Shared Drive preserve the file ID and attachment reference?
- Which `accountId` does Mail use in delegation, and does that account expose
  the blob access capability and issue download tokens?

## Sources

- [ADR-0096: Drive intent handshake](0096-postmessage-handshake-for-drive-intent-webview.md)
- [ADR-0108: Workplace call transport](0108-workplace-call-transport.md)
- [ADR-0114: Delegated mailbox access](0114-delegated-mailbox-access.md)
- [tmail-backend: Unauthenticated Blob Access](https://github.com/linagora/tmail-backend/blob/master/docs/modules/ROOT/pages/tmail-backend/jmap-extensions/unauthenticatedBlobAccess.adoc)
- [cozy-stack: upload from a source URL](https://github.com/cozy/cozy-stack/pull/4968)
- [Mail manifest grants for reference access, closed: Mail asks Drive through intents](https://github.com/linagora/cozy-twakemail/pull/58)
- [Mail React UPLOAD](https://github.com/Crash--/twake-mail-frontend/pull/1203)
- [Mail React LOOKUP](https://github.com/Crash--/twake-mail-frontend/pull/1205)
