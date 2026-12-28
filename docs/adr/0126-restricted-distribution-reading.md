# 126. Restricted distribution when reading an email

Date: 2026-12-18
Updated: 2026-12-18
Updated: 2026-12-24
Updated: 2026-12-28

## Status

Accepted

## Context

- An administrator can turn on restricted distribution for an account by giving it a label whose keyword is `dr`. An email that carries the `dr` keyword must then stay among the people of its conversation: it can be read and answered, not forwarded, printed or edited as a new email.
- The client learns whether an account has that label only from `Label/get`. Until then it cannot tell an email with `dr` from an ordinary one.
- The label controller loads the labels only while the label setting is on, and the shown account can be a delegated one, so the existing label state cannot answer the question for every account.

## Decision

- `restrictedDistributionLoadProvider` (Riverpod, keep-alive) runs its own `Label/get` for the shown account, whatever the label setting says. It watches the account id, so a switch to another account, delegated or not, loads that account's labels and never reuses the previous status. An account without the labels capability is `off` without any request.
- A failed `Label/get` throws, so Riverpod retries it with its default backoff, capped at 6.4 seconds between tries, 10 times (about 40 seconds). Then a warning is logged and the status stays `unknown` until the next pushed label change or return of the app to the screen, so a failure that cannot recover, such as a refused `Label/get` on a delegated account, does not send a request every few seconds for the life of the app.
- The provider loads again on each label change pushed for the shown account and each time the app comes back to the screen (`AppLifecycleListener.onShow`), so a `dr` label created during the session takes effect. Pushed label changes reach the client only while the label setting is on, the return to the screen covers the other case. A reload keeps `on` until it answers. Any other previous status reads as `unknown` meanwhile, so a `dr` label added to an account that was `off` cannot leave Forward on an email with `dr` while the labels load. An email without `dr` is never affected, so Forward does not flicker on ordinary emails.
- `restrictedDistributionStatusProvider` is `on` or `off` once the labels are loaded, and `unknown` while they load or after a failure.
- The action guards fail closed: an email with `dr` is restricted while the status is `on` or `unknown`. Forward, Print and Edit as new email leave the bottom bar, the app bar, the email menus of the reading view, the mailbox and the search results, and the thread detail, and the controller refuses them when they still arrive, from a keyboard shortcut for instance. Print also leaves the PDF preview of the email's attachments, and the open preview follows a change of the status.
- A neutral banner with a lock and one sentence stands above the subject, or above the sender for the later emails of a thread. It is shown only while the status is `on`, so a failed load never tells the reader that a normal email is restricted.
- Each email of a thread is judged on its own keywords. Reply, Reply all and Download as EML stay.
- The composer offers Restricted distribution in its More menu on web, mobile and tablet while the status is `on`, and also while its own email is restricted, so an option turned on can still be turned off when the labels fail to load. A lock icon before the subject, with a tooltip, shows that it is on, also while the labels load or after they fail to load, since the email is still sent restricted then. The account turning out to lack the `dr` label drops the restriction without counting as an edit, so an unedited draft does not ask to be saved on close, while a save keeps the restriction it submitted as its baseline.
- A restricted composer email is sent and saved as a draft with the `dr` keyword and the header `X-Twake-Restricted-Distribution: true`. A draft, an email edited as new, a composer reopened after a reload and an email of the sending queue start with the restriction of their own keywords. Every other composer starts without it.
- The composer flag lives in `composerRestrictedDistributionProvider`, a keep-alive Riverpod family keyed by composer id and reset to off when the composer closes. A restricted template keeps the keyword, so a composer opened from it is restricted. Widgets watch it. `ComposerController` has no context when it sets the flag up or builds the email, so it reaches the flag through `ComposerRestrictedDistributionSource`, which `ComposerRestrictedDistributionBindings` hands the container once (an exception of ADR-0092).
- A reply to a restricted email is forced restricted: the option is on and locked, recipients can be removed but not added or edited, the identity adds no Bcc or Reply-To, and Print and Save as template are gone. The lock follows the keyword of the answered email and the live status of the account, so it also applies when the `dr` label appears while the composer is open. A forward opened before that is locked the same way.
- A draft of a reply records what it answers in the header `X-Twake-Answering: $answered <emailId>`, the format of the React client. A reopened draft, or a restored composer, starts locked and is released only once it is known not to answer a restricted email: the answered email is read with `GetEmailByIdInteractor` and has no `dr`, or the draft has neither that header nor In-Reply-To. An answered email that is gone or cannot be read keeps the lock. A draft loaded from the cache without its headers has them read again from the server, past the cache, and keeps the lock until they arrive. A save waits for that read before it reads the editor, so it keeps what the draft answers and the text typed meanwhile. The saving dialog is open during that wait, so the email cannot be sent or closed under the save, and Cancel ends the wait without saving. The wait ends after 10 seconds, and the draft is then saved locked with an unknown answered email. The interactor is resolved with `Get.find`, as the composer extension that needs it has no constructor to inject into.
- Widgets read the status with `ref.watch`. The controllers read it with `ProviderScope.containerOf` on the context they already have, not with the frozen `appProviderContainer` (ADR-0092). Without a context the status is `unknown`, so the guard stays closed.

## Consequences

- Forward and Print are never offered for a restricted email, not even for the moment the labels take to load.
- On an account whose labels fail to load, every email with `dr` loses Forward, Print and Edit as new email until a retry or a later reload succeeds, without a banner. An email without `dr` is never affected.
- One extra `Label/get` per shown account, also when the label setting is off, plus one per pushed label change and per return of the app to the screen.
- The PDF preview exists on web only. On mobile an attachment opens in the system viewer, which the app cannot restrict.
- Outside an answer to a restricted email, a composer email is restricted only by the sender's choice. A reply the author restricted by hand stays free once reopened.
- The lock is a client-side rule. Keeping the message inside the platform is the server's job.
- Covered by unit tests on the domain rules, the providers (load, failure, bounded retry, reload on push and on return to the screen, account switch, delegated account without labels), the guards, the menus, the banner and the PDF viewer, including a status change while the preview is open, and by Patrol e2e tests on the reading view, the PDF preview and the composer (option hidden without the `dr` label, keyword and header on the Sent copy, nothing left once turned off).
- A locked draft that no longer names what it answers is saved with `X-Twake-Answering: $answered unknown` and stays locked, also when the restriction was set by hand and the draft was read from a cache without headers. An email queued offline keeps what it answers in its queue entry, so that once reopened it is judged like a draft. That value stays local and is never sent.
- A draft that is not restricted is never locked when reopened, even when it answers a restricted email, for example one saved by an older app: the lock is set when the reply opens, as in the React client, and no other mail client checks it again either.
- A restricted forward draft, or a queued forward, is checked like a reply once reopened: it stays locked when the forwarded email is restricted, gone or unreadable. This covers a restricted email forwarded from another client. A forward the author restricted by hand is free again once the forwarded email is read, so it stays locked while offline.
