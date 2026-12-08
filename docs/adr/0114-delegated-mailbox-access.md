# 114. Delegation: use the mailboxes delegated to me

Date: 2026-10-20
Updated: 2026-10-28
Updated: 2026-10-29
Updated: 2026-11-02
Updated: 2026-11-03
Updated: 2026-11-09
Updated: 2026-11-11
Updated: 2026-11-10
Updated: 2026-11-12
Updated: 2026-11-16
Updated: 2026-11-20
Updated: 2026-11-25
Updated: 2026-11-27
Updated: 2026-12-02
Updated: 2026-12-04
Updated: 2026-12-07
Updated: 2026-12-08

## Status

Proposed

## Related ADRs

- [ADR-0017](./0017-email-cache-guideline.md), [ADR-0027](./0027-use-tuplekey-store-data-cache.md) — cache keys carry the account
- [ADR-0086](./0086-android-composer-draft-loss-on-background.md), [ADR-0112](./0112-web-composer-reload-snapshot.md) — composer restore (Android, web reload)
- [ADR-0092](./0092-upgrade-flutter-riverpod-3.md), [ADR-0103](./0103-urgent-exception-handling-for-riverpod-flows.md) — new state in Riverpod
- [ADR-0116](./0116-team-mailbox-switch.md) — team mailboxes in the same switcher

## Context

- Delegation ([#4977](https://github.com/linagora/tmail-flutter/issues/4977)): an owner lets a delegate read, send and organize mail in the owner's mailbox, without access to the owner's settings. This ADR is phase 1, the delegate side: see the mailboxes delegated to me and switch to one. The owner side and the link of the §5 email come later.
- Backend ([James ADR-0064](https://github.com/apache/james-project/blob/master/src/adr/0064-account-delegation.md), [tmail-backend #530](https://github.com/linagora/tmail-backend/issues/530)): each mailbox delegated to me is an extra account in my `Session.accounts`, with `isPersonal: false` and `name` = the owner's address. Standard JMAP calls with its `accountId` act on the owner's mailbox, and `Identity/get` returns the owner's identities. So switching needs no new method, only "Remove your access" needs `DelegatedAccount/get|set`. Owner-only methods refuse a delegated `accountId`: `Forward/set`, `Settings/set`, `Keystore/set`, `LongLivedToken/*` and `Delegate/*`. The Firebase methods take no `accountId` and always act on my own account. tmail-backend sends each `StateChange` of an owner to the FCM subscriptions of the owner and of every delegate with push on (`FirebasePushListener`), keyed by the owner's `accountId`.
- Today one id, `MailboxDashBoardController.accountId` (my personal account), drives the view, push and caches. Settings gets the session and the quota from the dashboard and derives its own `accountId` from `session.accountId`.
- Design: [Figma web](https://www.figma.com/design/XqLqMINlZw09BdEHI8yLb9/Teammail---1.1?node-id=12064-19139), [Figma mobile](https://www.figma.com/design/XqLqMINlZw09BdEHI8yLb9/Teammail---1.1?node-id=12712-45634).

## Decision

### Two account ids, behind the server capability

```
mine   = session.accountId                  // my personal account, the existing dashboard.accountId
active = the account picked in the switcher  // mine or a delegated account, mine by default

delegation on = session has urn:apache:james:params:jmap:delegation   // no Preferences toggle since T-20
```

- One rule, one provider: `delegationEnabledProvider` exposes that rule. `ActiveAccountNotifier.canSelect` applies the same rule for a delegated target via `isDelegationEnabled` (not the provider, which would cycle because the provider watches the notifier); `mine` stays selectable. Start (T-14), notification taps, intents and the switcher entry points call `canSelect` / `switchTo` only — no second `if` of their own.
- Delegation off (no capability) or no delegated account: `active` = `mine` and there is no switcher, so the app works as today, apart from the cleanup of ended delegations and my aliases counting as "me".
- One mailbox is shown at a time. A delegated mailbox is never merged into my folder tree. A web reload and a mobile app restart keep the shown account (see Start on a delegated account). A sign-in still lands on `mine`, as it lands on a plain `/dashboard` today.
- An owner is shown by name and address when a name is known, otherwise by address only. The session gives only the address, so the name is that of the user's contact with exactly that address (decision 2026-12-01 in `docs/decisions.md`).

History: from T-06 to T-19 an experimental Preferences toggle also gated delegation. Turning it off while a delegated mailbox was shown switched back to `mine`, and that switch was refused with a toast while a composer was open. T-20 removed the toggle.

### One source for the shown account

```dart
class ActiveAccount with EquatableMixin {
  final Session session;
  final AccountId accountId;

  ActiveAccount.personal(this.session) : accountId = session.accountId;
  ActiveAccount.delegated(this.session, this.accountId);

  AccountId get personalAccountId => session.accountId;
  bool get isDelegated => accountId != personalAccountId;
  String get ownerEmailAddress => isDelegated ? session.accounts[accountId]!.name.value : session.getOwnEmailAddressOrEmpty();
  bool supportsCapability(CapabilityIdentifier capability) => capability.isSupported(session, accountId);

  @override
  List<Object?> get props => [session, accountId];
}
```

- `ActiveAccount` is Riverpod state, bridged once into the GetX dashboard. Every reader of the shown mailbox depends on it, not on `MailboxDashBoardController`. `dashboard.accountId` keeps meaning `mine` and is never written by a switch.
- `ownerEmailAddress` is "me" in the shown mailbox: my address on `mine`, the owner's address on a delegated account. It replaces `ownEmailAddress`, `getOwnEmailAddress*` and `session.username` wherever they mean "me" in the view and the composer.
- A user can own several addresses (aliases). "Me" is shown with one address, `ownerEmailAddress`, in the avatar, in the switcher and as the sender when no identity is loaded. "Me" is matched against `ownerEmailAddresses`: `ownerEmailAddress` plus the email of every identity loaded for `active`, minus the addresses of the other accounts of the session and of the team mailboxes of the shown account (`emailTeamMailBoxes`), so an identity that sends as another account's owner or as a team is not "me". `ownerEmailAddresses` is derived from `ActiveAccount` and those identities, and is `{ownerEmailAddress}` until they load. The match decides "sent by me", the addresses reply-all leaves out and the reply-all button. The "From me" chip sets `from` to `ownerEmailAddresses` (one `from` condition per address, joined by OR) and is shown selected when `from` equals that set. On `mine` this also recognizes mail to or from my aliases, which today match only the username address.
- The view checks capabilities with `supportsCapability`, since a delegated account can lack a capability that `mine` has. `supportsCapability` reads only the `accountCapabilities` of that account, never the session-level `capabilities`. `getCapabilityProperties` falls back to the session-level `capabilities` when the account does not list the capability or its entry fails to parse (`EmptyCapability`). For an account the session lists with `isPersonal: false` it no longer falls back, except for `urn:ietf:params:jmap:core`, whose limits RFC 8620 defines for the server, so a capability that account does not list returns null. `mine` and account ids the session does not list keep today's fallback. Support tests written as `getCapabilityProperties(...) != null` (e.g. `validateCalendarEventCapability`) then stay correct on a delegated account. A feature whose service is bound once to `mine` (AI Scribe, AI Needs Action, Drive upload-from-url, TMail contact autocomplete) is offered only while the shown account supports its capability too (AI Scribe also needs a Scribe endpoint on it), so a delegated account never uses a feature of `mine` it lacks. A switch sets up the contact autocomplete of the shown account (its bindings and `minInputLength`), since the session setup does it for `mine` only. A GetX binding registered for an earlier account outlives a switch, so a feature checks the capability of the shown account where it is used, never the presence of its binding: read receipts need `urn:ietf:params:jmap:mdn` on it, and Send needs `urn:ietf:params:jmap:submission`, otherwise Send says the mailbox cannot send instead of leaving a refused copy in Outbox. The Drive fallback for an oversized attachment is not one of them: it uploads to my own Drive and puts only a share link in the mail, so it stays on.
- Every session read rebuilds `ActiveAccount` from the new session. It keeps `accountId` while the session still lists it with `urn:ietf:params:jmap:mail`, otherwise it becomes `ActiveAccount.personal` (see Revocation). `ActiveAccount.delegated` is only built for an account the session lists with `urn:ietf:params:jmap:mail`, so the switcher never offers a mailbox it cannot open.
- A change of signed-in user also starts from `ActiveAccount.personal`, so a later multi-account login switches sessions above `ActiveAccount` without changing its readers.

### What changes in the code base

Every reader of the dashboard `accountId` is classified: the shown mailbox moves to `ActiveAccount`, everything personal stays on `mine`. A missed reader stays on `mine`, so it can never change the owner's settings. State loaded for `active` (quota, mailbox ids, identities) is never handed to a `mine` area. The quota banner (`QuotasController`) reloads when `ActiveAccount` changes, not on `dashboard.accountId`, so it shows the quota of the shown mailbox. `goToSettings` and `goToVacationSetting` stop passing the dashboard's `octetsQuota` as `quota` of `ManageAccountArguments`, so Settings runs `GetQuotasInteractor` on `mine` itself.

A test lists the remaining readers of `dashboard.accountId` and of the "me" sources (`ownEmailAddress`, `getOwnEmailAddress*`) and fails on a new one. Its first list holds every reader found today, among them the composer (with AI Scribe and Drive's `composerAttachmentExtensionRegistryProvider`), folders, email view, thread, thread detail, search, filters, labels, quotas, spam report, sending queue and ecosystem. T-02 empties the shown-mailbox part of it before the entry points merge. New code reads `ActiveAccount.accountId` for the shown mailbox, `ActiveAccount.personalAccountId` for personal data and `ownerEmailAddress` for "me".

| Area | Account | Why my own account does not regress |
|---|---|---|
| Mailbox view: folders, emails, search, flag, move, delete, labels, spam, quota, contact autocomplete | `active` | Same value while `active` = `mine` |
| Composer, identities, "me" in views and filters | `active`: the owner's identities and folders, reply-all leaves every address of `ownerEmailAddresses` out | Same, plus my aliases now count as "me" |
| Settings, vacation, filters, forwarding, server settings, AI Scribe, ecosystem, Drive attachments | `mine`, AI Scribe and Drive picker attachments only while the shown account has their capability too, and Settings and the rule filter entries of the mailbox view are hidden while a delegated account is shown (see Settings) | Untouched, so the owner's settings are unreachable |
| Notification tap, share and `mailto` intents (mobile) | The account of the notification, `mine` for an intent: a tap while another account is shown switches to the notification's account first, then opens the email (see Sync). A share or `mailto` intent switches to `mine`, then opens the composer. An intent starts outside the app, where the user cannot see which mailbox is shown, so it composes as me: a mail sent by mistake then goes out in my own name, never in the owner's. A refused switch drops the tap or intent with a toast | Unchanged when `active` = `mine` and delegation is off |
| Web URL and history | Every URL of a delegated account carries `account=<accountId>` next to its mailbox and email ids, the `.eml` preview tab included. Reload, Back, a new tab and "Open in new tab" then show the same account, folder and email. A switch pushes the target's Inbox URL once it succeeds. A refused or rolled-back switch leaves the URL unchanged. Back or Forward to an entry of another account runs the normal switch (refused while a composer is open, the URL is put back). An entry whose account is no longer delegated is handled like a start (see Start on a delegated account) | Unchanged on `mine`: its URLs carry no `account`. A URL without `account` has to mean `mine` anyway (bookmarks, links and history entries from before delegation), so adding it on `mine` would only give the same page a second URL. It also keeps a reload after another user signs in on the same browser on that user's own mailbox |

### Settings

- Settings is reached from `mine` only. With `active` delegated, one rule, `ShownAccountCapabilities.canOpenSettings` (false only while a delegated account is shown), hides every entry: "Manage account" in the avatar menu and the settings button of the mobile mailbox bar. `ShownAccountCapabilities.showsMyVacationBanner` hides the vacation banner too, since it shows and ends my own vacation. The web avatar menu keeps Sign out. On mobile, Sign out sits inside Settings and is hidden with it: the user switches back to `mine` to sign out. The web identity-cache restore opens Settings on `mine` only.
- Mail actions whose JMAP method carries no account id, or that change my own mail account, are off while a delegated account is shown. `ShownAccountCapabilities.canRecoverDeletedMessages` hides "Recover deleted messages", since `EmailRecoveryAction/set` restores into `mine`. `canCreateFilter` also hides "Create a rule" in the composer recipient menu. `openCreateEmailRuleView` checks it for all its callers, and `EmailActionReactor` keeps the quick rule of the email view hidden. `offersMyPremium` drops the premium offers, since they upgrade `mine` and not the shown quota.
- `ShownAccountCapabilities` also carries the other personal-only gates of the view (`canCreateFilter`, `canCreateDefaultFolders`, `canUseNotificationKeychain`). T-02.5 owns those fields and their call sites; T-02.4 shipped `canOpenSettings` and `canCreateFilter`.
- `/settings` opened while a delegated account is shown goes to the dashboard of that account. A page load of `/settings` carries no `account`, so it starts on `mine`.
- Settings still reads `mine` only, so an entry that a later change forgets to hide still cannot reach the owner's settings.

### Local data

- No database schema change or migration: cache keys already carry the account id (ADR-0027), so a delegated account's mailboxes and email lists are cached apart from mine.
- No received email is stored for offline reading in a delegated account: `StoreOpenedEmailInteractor` (mobile) and the new-email download run for `mine` only.
- Each mail in the send queue stays bound to the account it was written in.
- A delegated draft (composer restore on web reload and Android) is restored only when that mailbox is shown, and is removed on logout. A start runs the switch to the remembered or URL account first, then restores the snapshot of the shown account. A restore that meets a running switch, such as the switch of a notification tap at start, waits for it to end. On Android it then restores the snapshot of the account the switch ends on, on web it reopens the snapshots only if that account is still shown. A switch whose load ends with a composer open falls back. A restored draft stays in the account it was saved in, even if another mailbox is shown later: it loads that account's identities, saves, sends and uploads Drive files there, and checks upload-from-url on it. Drafts of `mine` restore as today.
- The cleanup of ended delegations is described under Revocation.

### Sync

- Foreground WebSocket: one connection per session, kept across switches. Each `StateChange` is filtered by account: `changed[active]` refreshes the view, `changed[mine]`, and with delegation on the `changed` entry of every delegated account the session lists, keep the delivery state and notification removal. Offline bodies stay on `changed[mine]`. Other accounts are dropped, then caught up through `/changes` when they are opened. This is today's filter while `active` = `mine`. The connection stays bound to `mine`: `injectWebSocket` and `WebSocketController.initialize` keep one account parameter, renamed `personalAccountId` (T-03), for the capability check, the connection and the `changed[mine]` key. The shown account is not passed in. For each `StateChange` the filter reads `activeAccountProvider` and the switch state, and skips `changed[active]` while a switch runs, so a switch never reconnects. The label setting of `mine` alone sets its push types, and `initialize` on the open connection of `mine` only re-sends `WebSocketPushEnable` when they change.
- T-03 keys both debouncers and `EmailChangeListener` by account, so one account's push never hides another's in the 2 s or 30 s window. The 2 s debouncer of `WebSocketController`, which keeps only the last `StateChange` today, and the 30 s FCM background debouncer merge the `changed` maps of their window per account. `EmailChangeListener`, a singleton with one `_accountId` today, keeps its account and stored Email state per account. The only difference from today is that events the current debouncers drop are kept.
- FCM push and system notifications: with delegation on, `changed[mine]` and the `changed` entry of every delegated account the session lists raise notifications, so a delegate catches up with the owner's mail on time. A delegated notification names the owner and carries its `accountId` (Android payload, iOS `userInfo` and the click channel, a payload without one means `mine`). Its tap switches to that account (refused while a composer is open), and its email body is not stored offline. The Email state of each delegated account is stored as its notification baseline when delegation turns on or the account first appears in the session, so its first push already notifies. A delegated account whose baseline is missing takes the state of its next push as baseline instead of diffing from an older cached state: Android shows nothing for that push, and the iOS extension, which cannot drop a push, shows the generic new-email notification and lists no email. On Android the baseline sits under its own cache key, read only while no push cursor exists, so it never overwrites a cursor written by any isolate. On iOS the app re-reads the keychain before writing and keeps a cursor the extension stored meanwhile. The extension runs in another process and the keychain has no compare-and-set, so a push landing between that read and the write can still be replaced by the older baseline, and the next push shows its emails a second time. A per-account keychain item added with `SecItemAdd`, or a file lock shared through the App Group, would close it, at the cost of a keychain format migration. The baselines and the tap of a delegated notification wait until the saved settings are read, since the defaults turn delegation off.
- With delegation off, or for an account the session does not list, delegated entries are dropped on Android. The iOS notification extension cannot drop a push, so it keeps today's generic notification for them. With delegation on, the app adds to the keychain entry of `mine` (`KeychainSharingSession`) a list `delegatedAccounts`, one item per delegated account the session lists, with its `accountId`, `emailDeliveryState` and `mailboxIdsBlockNotification`. The extension (`NotificationService`) handles every account of the payload, not only the first one as today. It reads the keychain entry of that account as today, otherwise the entry of `mine` whose `delegatedAccounts` lists it. For a delegated account it calls JMAP with the credentials and `apiUrl` of `mine` and that `accountId`, compares with the delivery state of its item and writes the new state back into that item. Dart `KeychainSharingSessionExtension.updating` and Swift `updateEmailDeliveryState` and `updateTokenOidc` copy the entry field by field today, so each of them keeps `delegatedAccounts` when it rebuilds the entry of `mine`.
- Session: with delegation on, it is also re-read on resume (at most once a minute), after "Remove your access" and on `accountNotFound`, since the server does not push session changes. Settings takes each re-read session from the dashboard, so "Delegated to me" never keeps a removed entry. With delegation off the session is read at start only, as today.

### Switching

1. Refused while a composer is open or another switch runs. The switcher stays disabled until the switch ends.
2. Input is blocked and every open dialog, sheet, menu and page above the dashboard closes, such as the destination picker, so no action on the old list goes out with the new account. The selected folder, the opened email and the search are cleared, so the target opens on its Inbox, and `active` is set to the target.
3. Folders and the first page of emails load from cache first, then `/changes`. Identities load from the server. A modal loading dialog appears after 300 ms, stays at least 500 ms and offers Cancel (no design yet).
4. The switch ends on success, failure, cancel or a 30 s timeout, and the dialog closes. On failure, cancel or timeout `active` goes back to the previous account, opened on its Inbox, and a toast says "Couldn't open [Owner]'s mailbox". The previous account then runs `/changes` from its loaded state, which picks up what arrived during the switch. Its folder and search are not restored.

- A switch to `mine` (revocation, notification tap of `mine`, intent) never rolls back to a delegated account. On failure, cancel or timeout `mine` is shown from cache with the error toast, and a pending tap or intent is dropped.
- The switch state is `Idle(lastAttemptId)` or `Switching(attempt)`, where `SwitchAttempt(id, from, to)` is one try to change the shown account. Going back after a failure, cancel or timeout is a new attempt too. Every view result (load more, search, opened email, refresh) is stamped with the id of the attempt it was requested in, or of the last one when no switch runs. One check where view results are consumed drops a result whose attempt is no longer current, so a cancelled or timed-out switch never paints stale data into a later one, even to the same account.
- `StateChange` events for the target are not applied while the switch runs. The switch ends with `/changes` from the loaded state, which picks up what arrived meanwhile.

### Start on a delegated account

- Web: the `account` of the URL, with its folder and email. Android and iOS app: the last shown account, kept per signed-in username in local storage. It is set to `mine` on sign-in and each time `mine` is shown, written after each successful switch, and removed on logout. A cold start from an intent starts on `mine`, and from a notification tap on the account of the notification, or on `mine` when delegation is off or that account is no longer listed.
- It is read once the session is loaded. If delegation is on, the session lists the account as delegated and the layout has its entry point (T-07, T-08, T-09), the app starts on it with the loading dialog of a switch, then opens the folder and email of the URL on web (the Inbox when they are gone) and the Inbox in the Android and iOS app, or the email of the tapped notification. If that load fails, is cancelled or passes 30 s, the app starts on `mine` with the error toast.
- Otherwise (delegation off, access ended, another user signed in, no entry point yet on that layout) the app starts on `mine` with an info toast, rewrites the URL to a plain `/dashboard` on web and forgets the account in the Android and iOS app.

### Revocation and ended delegations

- The server does not push a revocation, and James keeps the session `state` fixed, so the app notices it on resume or at the first `accountNotFound`. `accountNotFound` re-reads the session at once, not throttled, with one read in flight. After a failed re-read, `accountNotFound` waits 30 s before the next one, so a down session endpoint is not called on every failing request. If the account is still listed, later `accountNotFound` errors on it do not re-read the session before the next resume. This does not apply in the 30 s after a switch, since the error may come from a request of the mailbox shown before.
- If the shown mailbox leaves the session, the app switches to `mine`, warns, and closes every composer open in it. These count as lost in the warning below. Nothing of them moves to `mine`, since revoking access cuts the user off from that mailbox's mail.
- A switch in flight to the removed account is cancelled and its late results are ignored. A switch away from it goes on and falls back to `mine` on failure.
- The removed account's cache, content files, send queue, composer snapshots, its item in `delegatedAccounts` of the iOS keychain entry of `mine` and shown notifications under the signed-in username are deleted, even with delegation off (on the session read at start). Data of other usernames in the shared database (ADR-0027) is never touched. If it had unsent mail or saved drafts, a warning says how many are lost, also when it was not shown. When `mine` could not be shown, the error toast says it instead. Cleanups run one at a time, so a re-read that overlaps another one never deletes or warns twice. If a server session read during a cleanup lists the account again, the cleanup keeps its unsent mail and composer snapshots and does not count them as lost, since the user can write in that mailbox again. That keep holds for the rest of the run, even if a later read omits the account again, and each delete checks it again after reading its keys. `mine` is always in the session, so it is never deleted.
- An offline start of the Android and iOS app uses the cached session and starts on the account of the tapped notification, otherwise on the remembered account, from cache. Identities and `/changes` wait for the network instead of failing the start. The other delegated accounts stay hidden from the switcher until an online session confirms them. That session then applies the rules above, and the cleanup waits for it.
- With the session re-read (T-12), when the account list changes, WebSocket push is re-enabled, so a new delegation is live too.

### Tickets and merge order

Ids increase with implementation order. A later ticket never reuses a smaller id. Happy-path entry points and self-service land before edge cases (revocation, notifications, start-on-delegated).

| Id | Ticket | Depends on |
|---|---|---|
| DS-1..4 | Design system: person row + group, switcher chip + menu, stacked avatars + "Viewing ✕" chip, empty-state card. The switcher takes generic groups of items (id, name, address, avatar): my mailbox, delegated to me, and later team mailboxes | — |
| T-01 | `ActiveAccount` and the switch flow, no UI | — |
| T-02.1–2.5 | Classify every reader and every "me" source onto `ActiveAccount` or `mine`, view capabilities, stale view results, Settings quota, Settings entries hidden on a delegated account, composer and "me". One test per reader and per Settings entry, plus the test on new readers of `dashboard.accountId` and of the "me" sources | T-01 |
| T-03 | Realtime and FCM filter per account with delegated entries dropped, `delegatedAccounts` in the keychain entry of `mine` read by the iOS notification extension, per-account debounce (WebSocket, FCM background, email change listener) and "from cache" flag on the session result | T-01 |
| T-04 | Local data: no delegated bodies, cleanup of ended delegations, composer snapshots | T-01, T-03 |
| T-05 | Loading dialog | T-01 |
| T-06 | Experimental "Delegation" toggle in Preferences; `delegationEnabledProvider` (capability ∧ toggle); `canSelect` applies the same rule via `isDelegationEnabled` for delegated targets; turning the toggle off while a delegated mailbox is shown switches back to `mine` (refused with a toast while a composer is open, and the toggle stays on) | T-01, T-03, T-04 |
| T-07 | Web stand-alone avatar menu + "Viewing [Owner] ✕" banner (#4977 §9) and the "Couldn't open" toast. First `switchTo` entry point | T-02.1–2.5, T-03, T-04, T-05, T-06, DS-2, DS-3 |
| T-08 | Web Workplace switcher chip (#4977 §8). Reuses the switch wiring and toast from T-07 | T-07, DS-2 |
| T-09 | Mobile app, tablet, mobile web (Figma mobile) | T-07, DS-1, DS-3 |
| T-10 | `DelegatedAccount/get\|set` extension + data layer | — |
| T-11 | Settings › Delegation: "Delegated to me" + "Remove your access". `/settings?type=delegation` opens Settings › Delegation when the entry is shown, otherwise the default settings page with no delegation controls and no request | T-06, T-10, DS-1, DS-4 |
| T-12 | Session re-read and the revocation it turns on | T-06, T-07 |
| T-13 | Notifications of delegated accounts (kept by the filter when delegation is on, notification baseline, `delegatedAccounts` items in the iOS keychain, `accountId` in the payload) and their tap | T-09 |
| T-14 | Start on a delegated account (web URL `account=`, mobile last shown account). Goes through `canSelect` / `switchTo` only | T-02.1–2.5, T-06, T-07 |

T-01 to T-05 run on `mine` as soon as they merge, with no change of behaviour apart from my aliases counting as "me" (T-02.1–2.5). The switch flow of T-01 is reached only from the entry points. T-06 lands `delegationEnabledProvider` and wires `canSelect` before any path that can leave `mine` without a switcher (T-14) or show the switcher (T-07, T-08, T-09). Stand-alone (T-07) is the first web entry point so testers can use a normal chrome build. Workplace (T-08) and mobile (T-09) follow once that path is proven. Self-service (T-10, T-11) lands next so "Remove your access" works in the happy path. Session re-read (T-12), notifications (T-13) and start-on-delegated (T-14) are edge cases and come last. The entry points merge after T-02.1–2.5: without those readers, a switch would mix the two accounts in the composer, in "me" and in the quota shown in Settings. The toggle keeps them hidden from users while testers can turn them on. ADR-0115 ticket ids continue after T-14 when that ADR is updated.

```mermaid
flowchart LR
  S1["1. No visible change apart from aliases as me<br/>T-01, T-02.1–2.5, T-03, T-04, DS-1"] --> S2["2. Happy path: show and use<br/>T-05, T-06, T-07, T-08, T-09, T-10, T-11, DS-2, DS-3, DS-4"] --> S3["3. Edge cases<br/>T-12, T-13, T-14"]
```

A ticket whose UI works ships its e2e scenarios, on every platform that has that UI.

## Consequences

- Main regression risk: a reader classified on the wrong account. T-02 covers each existing reader with a test, and the test on new readers makes new code pick `ActiveAccount` or `mine`.
- No database schema change or migration.
- Delegation off or no delegated account: the app works as today, apart from my aliases counting as "me". The only extra work is the cleanup of ended delegations on the session read at start, which finds nothing to delete when no delegation was ever used.
- With delegation on, a delegate gets a notification for each new mail of every mailbox delegated to them.
- A revocation by the owner shows up only at the first failing request or the next resume. Giving up access with "Remove your access" re-reads the session at once.
- One mailbox at a time: a unified view of several mailboxes would need several active accounts and is out of scope.
- Team mailboxes are planned in [ADR-0116](./0116-team-mailbox-switch.md), as a scope of the shown account next to `ActiveAccount`, so no delegation ticket changes for them.

