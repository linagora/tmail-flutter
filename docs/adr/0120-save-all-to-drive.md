# 120. Save all attachments to Twake Drive

Date: 2026-12-02

## Status

Proposed

## Reference

- [#4791](https://github.com/linagora/tmail-flutter/issues/4791) Save to my Drive
- [#5237](https://github.com/linagora/tmail-flutter/issues/5237) ADR - Save all to Drive
- [#5208](https://github.com/linagora/tmail-flutter/issues/5208) Save all to Drive in the attachments header
- [ADR-0118](0118-save-attachment-to-drive.md) holds the per-file save

## Context

- A chip press saves one attachment. Save all saves every eligible attachment of an email.
- Both start from the same email and write to the same Drive folder.
- This ADR defines the queue they share, the button, the stop rules, the lifecycle and the feedback.

## Decision

### Queue

- One save queue per email, keyed `<accountId>:<emailId>`.
- A chip Save and Save all both add their files to it.
- A running queue takes only the new files.
- Skip a file that is saved, saving or queued, or has an invalid reference.
- Queue a file that is checking. It waits for its LOOKUP: a found file is skipped, a `null` or no answer is saved.
- A size-mismatched file is not queued. A Save press on it shows "Could not confirm the save,
  check Drive before trying again" and opens See in Drive, as ADR-0118 states.
- Save the files one after another, one UPLOAD at a time, in one Workplace session per queue run.
- Run the pre-save LOOKUP once per queue run, for all eligible attachments of the email. Reuse the store as ADR-0121 defines.
- If that LOOKUP gives no answer, save anyway. A numbered copy is possible.

### Save all button

- The button is a design-system component with no attachment or Drive types.
- States: hidden, enabled, busy.
- Show it when the email has at least 2 eligible attachments and at least one is not saved.
- Hide it when every eligible attachment is saved.
- While the queue runs it is busy and shows progress "n/m": n files finished, m files in the run.
- m grows when files are added to the running queue.
- A press on the busy button stops the queue (see Lifecycle).

### Rules

- Continue after a failure of one file.
- Stop on full Drive (`413`), on `403` after one new linked-token exchange, and on unsupported UPLOAD.
- A stop returns the remaining queued files to idle. They count as not saved.
- The linked token is never refreshed. The one new exchange also covers a token that expires during a long run.

### Lifecycle

- The queue keeps running when the user leaves the email. A save the user started is finished: leaving is not a cancel.
- A press on the busy Save all button stops the queue. The file in flight ends, and the queued files return to idle.
- The end-of-run toast shows wherever the user is in the app.
- Reopening the email shows the chips and the button with their progress.
- The queue lives in the app-level store of ADR-0121, which already outlives the email view.
- LOOKUPs for other opened emails can run beside the UPLOAD in flight.
- iOS holds background time for the UPLOAD in flight (ADR-0118). A cut ends that file as not confirmed. The remaining files continue on resume.
- Android requests no background time (ADR-0118). The queue continues while the WebView runs,
  proven for 60 s. A cut shows as a timeout or renderer loss: the file in flight ends as not
  confirmed and gets the fresh LOOKUP of ADR-0121. The remaining files continue on resume.
- An app kill drops the queue. Files already saved show again through LOOKUP on the next open.
- An account switch or logout stops the queue before its next file and drops its toast.

### Feedback

- One toast per queue run, shown when the run ends. Texts and counts are in ADR-0118.
  - All saved: "Saved to Twake Drive".
  - Some saved: the counts and the first failure cause.
  - None saved: the total-failure cause.
  - Stopped: the counts and the stop cause. Files the stop returned to idle count as not saved.
  - Nothing started, every file skipped: no toast.
- Files added to a running queue join that run's toast.
- Organize gets the files saved in that run, with or without a reference. Files that LOOKUP found are not included.

## Limitations

Not proven yet:

- iOS memory over a long queue, with LOOKUPs for other emails beside it.
- The linked token lifetime over a long queue.
- Android background beyond 60 s, including the Android 14 cached app state.

## Consequences

- A chip press during a running queue never starts a second flow, so no two UPLOADs run for one email.
- The per-file outcomes, errors and toast texts stay in ADR-0118. This ADR only fixes how files are grouped into runs.

## Sources

- [ADR-0118: Save an attachment to Twake Drive](0118-save-attachment-to-drive.md)
- [ADR-0121: Drive LOOKUP and the saved state of attachments](0121-drive-lookup-saved-state.md)
- [ADR-0119: Shared Drive intent message router](0119-drive-intent-message-router.md)
