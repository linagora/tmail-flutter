# 120. Save all attachments to Twake Drive

Date: 2026-12-02

## Status

Proposed. Amended by [ADR-0125](0125-reuse-drive-token.md) (the one new exchange on `403`).

## Reference

- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive
- [#5237](https://github.com/linagora/tmail-flutter/issues/5237) ADR - Save all to Drive
- [#5208](https://github.com/linagora/tmail-flutter/issues/5208) Save all to Drive in the attachments header
- [ADR-0118](0118-save-attachment-to-drive.md) holds the per-file save

## Context

- A chip press saves one attachment. Save all saves every eligible attachment of an email.
  An eligible attachment has a blob ID and a reference Drive accepts: no `:` or `/` inside a part of `<accountId>:<emailId>:<blobId>`, 256 characters at most.
  LOOKUP and Save all use only eligible attachments.
  The chip of an attachment that is not eligible shows no Save, like an attachment without a blob ID.
- Both start from the same email and write to the same Drive folder.
- This ADR defines the queue they share, the button, the stop rules, the lifecycle and the feedback.

## Decision

### Queue

- One save queue per email, keyed `<accountId>:<emailId>`.
- A chip Save and Save all both add their files to it.
- A running queue takes only the new files.
- Skip a file that is saved, saving or queued.
- Queue a file that is checking. It waits for its LOOKUP: a found file is skipped, a `null` or no answer is saved.
- Save the files one after another, one UPLOAD at a time, in one Workplace session per queue run.
- One UPLOAD runs per conversation view. Queues of the view run one at a time, in the order they started:
  the queue of another email waits until the running queue's run ends, then runs.
  A waiting queue counts as running: its Save all is busy at "0/m" and it takes new files.
  A Stop press removes it: its files return to idle and no toast shows, since nothing started.
  Each queue keeps its own n/m and toast.
- Before the first save of a run, use the email's stored LOOKUP answer while it is fresh, or the LOOKUP running for the email.
  Otherwise run one LOOKUP for all eligible attachments of the email. Freshness is defined in ADR-0121.
- A fresh stored `null` is not checked again. A file another device saved in those 60 s can become a numbered copy.
- If that LOOKUP gives no answer, save anyway. A numbered copy is possible.

### Save all button

- The button is a design-system component with no attachment or Drive types.
- States: hidden, enabled, busy.
- Show it when the email has at least 2 eligible attachments and at least one is not saved.
- Hide it when every eligible attachment is saved.
- While the queue runs it is busy and shows progress "n/m": n files finished, m files in the run.
- m grows when files are added to the running queue.
- A press on the busy button stops the queue (see Lifecycle).
  The busy button shows a stop icon beside "n/m", and its label reads "Stop saving".

### Rules

- Continue after a failure of one file.
- Stop on full Drive (`413`), on `403` after one new linked-token exchange, and on unsupported UPLOAD.
- A stop returns the remaining queued files to idle. They count as not saved.
- Such a stop also ends the waiting queues of the view: their files return to idle, and only the running queue's toast shows.
- The linked token is never refreshed. The one new exchange also covers a token that expires during a long run.

### Lifecycle

- The queue belongs to the conversation view: the shown thread when threads are on, else the shown email.
- Collapsing an email inside the thread does not stop its queue.
- Leaving the view stops every queue in it where it is: the file in flight is cut,
  the queued files return to idle. No toast shows.
- A press on the busy Save all button of the running queue stops it the same way and shows its toast.
- Reopening the email reads saved files from the store of ADR-0121.
  A cut file shows checking until its fresh LOOKUP (ADR-0121).
- LOOKUPs for other emails of the thread can run beside the UPLOAD in flight.
- iOS holds background time for the UPLOAD in flight (ADR-0118). A cut after the data was sent ends that file as not confirmed. A cut before it ends the file
  as not saved, with "Could not reach Drive". The remaining files continue on resume.
- After a file fails while the app is in the background, the remaining files, of this email or the next one,
  continue once the app is visible, focused or not.
- After a Workplace session fails while the app is in the background, the files of that email end as not saved.
  The next email continues once the app is visible, focused or not.
- Android requests no background time (ADR-0118). The queue continues while the WebView runs,
  proven for 60 s. A cut shows as a timeout or renderer loss: the file in flight ends as not
  confirmed and gets the fresh LOOKUP of ADR-0121. The remaining files continue on resume.
- An app kill drops the queue. Files already saved show again through LOOKUP on the next open
  of an email that has the `savedtodrive` keyword. Without it, a Save press finds them through the pre-save LOOKUP.
- An account switch or logout leaves the view and stops the queue.
  A result that ends after the store was cleared is dropped ([ADR-0121](0121-drive-lookup-saved-state.md)).

### Feedback

- One toast per queue run, shown when the run ends. Texts and counts are in ADR-0118.
  - All saved: "Saved to Twake Drive".
  - Some saved: the counts and the first failure cause.
  - None saved: the total-failure cause.
  - Stopped by full Drive, `403` or unsupported UPLOAD: the counts and the stop cause.
    Files the stop returned to idle count as not saved.
  - Stopped by the user: the counts only. Files the stop returned to idle count as not saved.
  - Nothing started (every file skipped, or a waiting queue ended): no toast.
- Files added to a running queue join that run's toast.
- The toast of a later queue run replaces the one on screen, and its Organize with it.
- Organize gets the files saved in that run, with or without a reference. Files that LOOKUP found are not included.

## Limitations

Not proven yet:

- iOS memory over a long queue, with LOOKUPs for other emails of the thread beside it.
- The linked token lifetime over a long queue.
- Android background beyond 60 s, including the Android 14 cached app state.

## Consequences

- A chip press during a running queue never starts a second flow. Queues of one conversation view run one after another, so one UPLOAD runs per view.
- The per-file outcomes, errors and toast texts stay in ADR-0118. This ADR only fixes how files are grouped into runs.

## Sources

- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
- [ADR-0121: Drive LOOKUP and the saved state of attachments](0121-drive-lookup-saved-state.md)
- [ADR-0119: Drive intent messages on mobile](0119-drive-intent-messages-on-mobile.md)
