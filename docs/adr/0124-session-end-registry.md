# 124. Session-end registry

Date: 2026-12-09

## Status

Proposed

## Reference

- [ADR-0092](0092-upgrade-flutter-riverpod-3.md) freezes `appProviderContainer`
- [ADR-0114](0114-delegated-mailbox-access.md) hands the container once to a binding
- [#5287](https://github.com/linagora/tmail-flutter/pull/5287) added the Workplace user info to the logout

## Context

- `BaseController._clearAllData` listed by hand everything a logout clears: delegation, shown account,
  Workplace user info, Sentry, interceptors, stored credentials, Hive, language, WebView, attachment keywords.
  Each feature with session state had to edit it.
- Session state was cleared in four places: that list, `endDelegationSession(context)`,
  the ecosystem registry on dashboard dispose, and the `/userInfo` failure branch of `ReloadableController`.
- That spread caused defects:
  - Without a widget context, the account switch session was never ended.
  - The ecosystem state was cleared only when a dashboard was disposed.
  - The `/userInfo` failure branch reset the Drive attachment setting, which belongs to the ecosystem,
    back to enabled.
  - The `/userInfo` answer lived in two copies, each reset by hand.
- The steps before the server sign-out differed per entry point and were spread over
  `_handleLogoutAction` and `logoutToSignInNewAccount`.

## Decision

### Registry

- `SessionEndRegistry` holds two kinds of handlers. It knows no feature.
- A `SessionPrepareHandler` runs before the server sign-out, only for the triggers it declares:
  `userSignOut` or `accountSwitch`. Prepare handlers run in registration order.
  A forced logout runs no preparation: it keeps the composers and the sign-in link for the same user.
- A `SessionTeardownHandler` runs after it, for every way a session ends, in a stage:
  `session`, `observability`, `storage`, `close`.
  Stages run in that order; the handlers of one stage run together.
- A failing handler is logged as a warning and never stops the others. Teardown never throws.
- `BaseController.clearAllData` only runs `teardown()` through `TwakeAppManager.runClearDataOnce`.
  The logout entry points only run `prepare(...)`, then the OIDC end-session and FCM destroy protocol.

### Ownership

- Each handler lives in the feature that owns the state it clears.
- `SessionEndBindings` is the one list of handlers. Adding session state means adding a handler there.
- `TwakeAppManager` owns the OIDC user info and publishes its Workplace FQDN when it is set or cleared.
- Only the ecosystem handlers write the Drive attachment setting.

### Provider container

- `SessionEndBindings` is handed `appProviderContainer` once, like `DelegationBindings` (ADR-0114).
  Logout runs from GetX controllers, sometimes without a widget context.
- No controller reads the container to clear session state.

## Consequences

- A logout ends the account switch session and clears the ecosystem state with or without a context or dashboard.
- `closeHive` now runs even when a storage handler failed; before, one failure skipped it.
- On mobile, a cache box that cannot be cleared has its file deleted instead, so a corrupt box no longer keeps the
  previous account's data on disk. This holds for every cache manager `clear()`, not only logout, except the recent
  search and recent login ones, which still only clear their box. If the file cannot be deleted either, the cache handler
  fails with a `CacheClearException` that names every box left on disk, and the registry logs it. Web does not delete:
  an IndexedDB delete waits for every other tab to close the database, which Hive never does, so the clear error is
  thrown as a `CacheBoxClearException` naming the box, and logged instead. The Sentry configuration and user boxes are
  cleared the same way, but `clearSentryConfiguration` logs their failure itself and does not fail the cache handler.
  The recovery of an unreadable token box (`token_oidc_cache_manager.dart`) is the exception: it still deletes that box
  on every platform, web included, as before.
- The logout cache clear waits for every box before it returns, even after one failed, so `closeHive` never runs under a
  clear still in progress.
- The stored credentials are deleted alongside the caches, as before, so one that never ends leaves no other on
  disk. The credentials handler is registered first and drops the interceptors before its first await, so no cache
  is touched while a request can still use them.
- An error in a prepare step no longer fails `logoutToSignInNewAccount`; it is logged and the switch goes on.
- `endDelegationSession` takes a `ProviderContainer` instead of a `BuildContext`.
- The OIDC end-session and the FCM registration stay outside the registry: their outcome decides whether teardown runs.
