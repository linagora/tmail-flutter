# 122. Share the server settings of the signed-in user through one cache

Date: 2026-12-09

## Status

Proposed

## Reference

- [#5279](https://github.com/linagora/tmail-flutter/issues/5279) Sender header when sending from a team mailbox
- [ADR-0092](0092-upgrade-flutter-riverpod-3.md) freezes `appProviderContainer`
- [ADR-0114](0114-delegated-mailbox-access.md) keeps the server settings on the signed-in account

## Context

- The dashboard, the Preferences screen and the composer each read the server settings with their own JMAP call.
- The composer now needs them for two defaults: always request a read receipt, and send anonymously from a team mailbox.
- Without a shared copy every new composition would fetch the settings again, which costs a round trip per composer on mobile.

## Decision

- `ServerSettingsCacheNotifier` (`@Riverpod(keepAlive: true)`) holds the last settings read or saved, with their account and read time.
- A reader gets them from `freshOptionsOf(accountId)` only when they belong to that account and are younger than 5 minutes, so a change made on another device shows up after that.
- Writers: the dashboard after its startup fetch and the composer after a cache miss, both only when no fresh entry exists so a save made while the fetch was in flight wins, and `PreferencesController` after a read or a save. `LanguageAndRegionController` clears the cache after it saves the language, since that save rewrites the settings.
- The cache always holds the settings of the signed-in account, also in a delegated view (ADR-0114).
- GetX code reaches the cache through `ServerSettingsCache`, implemented by `RiverpodServerSettingsCache`. `ServerSettingsCacheBindings` registers it once from `MainBindings` and hands it `appProviderContainer`.
- This is the second exception to the frozen rule of ADR-0092, after ADR-0114. Its readers and writers are GetX controllers with no `WidgetRef`, and the composer reads the cache while it sets up, before any widget of its own is mounted.
- Logout needs no hook: the cache is keyed by account and an entry expires after 5 minutes. A change made on another device can therefore take up to 5 minutes to reach a composer after a quick re-login.

## Consequences

- A composer opened within 5 minutes of the dashboard startup or of a Preferences visit sends no settings request.
- A failed fetch stores nothing, so the next reader tries again.
- When the composer moves to Riverpod, its controllers read `serverSettingsCacheProvider` through `ref` and the bridge goes away with the other `appProviderContainer` call sites.
- Unit tests cover the notifier (account match, age limit, clear), the dashboard and composer writes that keep a newer save, the Preferences and language controllers, and the composer (cache hit, a miss that stores, a failure that stores nothing).
