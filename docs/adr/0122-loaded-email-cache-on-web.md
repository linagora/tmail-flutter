# 122. Loaded email cache on web

Date: 2026-12-03

## Status

Accepted

## Context

- On web, reopening an email fetched its body again with `Email/get`. The loaded bodies were kept in `ThreadDetailController.cachedEmailLoaded`, which thread detail cleared on close.
- That map held the transformed HTML. `ImageTransformer` inlines every `cid:` image as base64, so each entry could weigh several MB.
- Mobile reads opened emails from its Hive and file store and never used that map.

## Decision

- `emailLoadedCacheProvider` (Riverpod, keep-alive) holds an `EmailLoadedCache`: the `Email` objects returned by `Email/get` with their body values, for one account at a time.
- The provider watches the shown account id, so a switch of account, a new dashboard or a sign out rebuilds it empty. The replaced cache is cleared on dispose.
- At most 20 emails. An email read again moves to the end, the oldest one is evicted first.
- `SingleEmailController` passes the cached email, with the keywords and mailboxes of the list email, to `GetEmailContentInteractor.execute(loadedEmail:)`. Off mobile the interactor then skips `Email/get` and runs the same transform as for a fetched email, inline image downloads included.
- A sent read receipt removes the email from the cache, so the next opening fetches the `$MDNSent` keyword. The cache remembers that receipt for the shown account, so a load started before it never caches a copy without `$MDNSent` nor asks for the receipt again. A receipt is bound to the account it was sent from, so one that lands after an account switch leaves the cache of the shown account alone. A cached `$MDNSent` is kept even when the list email does not have it yet, since only the server sets it.
- Mobile is unchanged: it never fills the cache and keeps its stored opened emails.
- `SingleEmailController` reads the provider with `ProviderScope.containerOf` on the navigator context, not the frozen `appProviderContainer` (ADR-0092). It gets no `BuildContext` of its own, and without a context the cache is skipped and the email is fetched as before.

## Consequences

- Reopening an email on web no longer fetches its body with `Email/get`. The displayed HTML is produced by the same pipeline as a first opening, so viewer, reply, forward and print get the same input as before.
- The cache holds server HTML only, no base64 images. Inline images are downloaded again on each opening, like any image the browser has not cached.
- Inside an open thread, expanding an email again also transforms it again and downloads its inline images again, where the old map served the transformed HTML. Closing and reopening the thread no longer fetches the bodies again.
- The HTML is sanitized again on each opening.
