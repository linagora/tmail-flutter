# Decisions

Decisions taken on tmail-flutter, oldest first. Append only: a decision that changes gets a new entry that replaces the old one and cites it. Entry format: the `twake-decisions` skill of [linagora/twake-guidelines](https://github.com/linagora/twake-guidelines/blob/main/skills/twake-decisions/SKILL.md).

Categories: UX, UI, Product, Architecture, Infra, Tech.

## 2026-11-24, [Infra] A fork pull request runs no code before a linagora member vouches for its head commit

- Decision: replaces the fork check of the PR image delivery, which let any fork run its tests and was approved by a comment tied to no commit: the Jenkinsfile starts with an `Authorize fork` stage: a pull request from a fork runs nothing of its own (build, tests, scripts, post actions) unless the fork owner is a linagora member, or a member approved its head commit, submitted a review "Build this please" on it, or commented "Build this please <sha>" with its full id. No credential is bound at pipeline level; `github` and `dockerHub` are bound only around the steps that use them (`withGithubCredential`, `withDockerHubLogin` with a throwaway Docker config). The block holding these helpers is the same in the Jenkinsfiles of twake-contacts-frontend, twake-calendar-frontend, twake-calendar-side-service, webadmin-proxy, tmail-flutter, esn-sabre, tmail-backend and twake-mail-admin, and is changed in all of them.
- Decided by: Benoit Tellier, after the twake-qa security review of twake-calendar-side-service (SEV-1, 2026-11-23); the pipeline of twake-contacts-frontend is the model.
- Why: the agents are persistent and shared, so code of a pull request that runs before the check can read a credential bound later in the same build, or leave a process behind for a later one. A review is tied to a commit by GitHub, unlike a comment, so a commit pushed after the approval is not built until a member reviews it again.
- Scope: `Jenkinsfile` and `JenkinsfileMobile`. The backend teardown in `post` runs only for an authorized build.

## 2026-11-25, [Architecture] On web basic auth, a sign out in one tab invalidates the login copy of every other tab through a marker in localStorage

- Decision: the basic-auth login of a tab lives in its sessionStorage next to a tag holding the sign-out marker (`basicAuthSignOutMarker` in localStorage) it was saved under. A user sign out replaces the marker. A tab whose tag no longer matches the marker rejects its requests, removes its own login copy and tag, and goes to the login page. Only the marker is read for this check, and the tab never clears shared data (Hive, marker, composer snapshots).
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5163.
- Why: sessionStorage is per tab, so no other tab learns of a sign out, and the password stayed usable in the tabs left open. Another tab may already be signed in again, so a leaving tab must not touch shared data.
- Scope: web basic auth only; OIDC and mobile are unchanged. `authentication_info_cache_manager.dart`, `sign_out_marker_storage.dart`, `basic_auth_tab_guard.dart` and the request interceptors.

## 2026-11-25, [UX] A tab signed out from another tab keeps its open drafts

- Decision: before a tab with a revoked login goes to the login page, it saves a reload snapshot of every open composer. It leaves without the browser leave prompt.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5163.
- Why: the user loses nothing typed, and the dashboard prompt cannot trap a tab that has already dropped its login.
- Scope: `basic_auth_tab_guard.dart`, `composer_manager.dart`.

## 2026-11-25, [UX] On web basic auth, a same-origin app route opened in a new tab inherits the login

- Decision: same-origin app routes open in a new tab without `noopener`, so the tab inherits a copy of the sessionStorage login and does not ask for it again. Other links and print tabs open with `noopener`. A tab with an opener removes the composer and identity drafts it copied, then detaches the opener.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5163.
- Why: the new tab keeps working without a second sign in, and a draft stays owned by the one tab that created it.
- Scope: `app_route_tab_environment.dart`, `html_utils.dart`, `child_tab_session_cleaner.dart`, `mailbox_action_handler_mixin.dart`, `email_action_controller.dart`.

## 2026-11-27, [Architecture] Settings › Delegation › With me re-reads the session when its list of owners differs from the session

- Decision: when the With me list loads and names a different set of owners than the shown session's delegated accounts, the session is re-read once and handed to the dashboard, so the account switcher offers the same mailboxes as the list. A load that fails, or that a newer load replaced, triggers no re-read. Re-reading on resume and on `accountNotFound` stays with linagora/tmail-flutter#5162.
- Decided by: Dat Vu, in linagora/tmail-flutter#5188.
- Why: the session is read only at sign in, so a grant or a revoke made while the app runs reached the With me list but not the switcher, which then offered a mailbox the server refuses or hid one just granted.
- Scope: `delegated_to_me_notifier.dart`, `delegated_to_me_section.dart`.

## 2026-12-01, [UX] A delegate is in the user's domain and is never a team mailbox

- Decision: the add delegates dialog suggests only contacts of the user's domain and refuses, before submit, an address of another domain (subdomains included) or of a team mailbox the user belongs to. Every refusal shows under the field instead of as a toast. A user name with no domain skips the domain check, and the server still refuses whatever the app lets through. The team mailboxes come from the mailbox cache only, so opening the dialog never fetches or rewrites it.
- Decided by: Dat Vu, in linagora/tmail-flutter#5227. Cache-only read agreed with the reviewers in linagora/tmail-flutter#5230.
- Why: James answers the same "User … does not exist" for another domain and for an unknown local address, so only a client check can give the reason, and a toast behind the dialog barrier was easy to miss.
- Scope: `add_delegates_notifier.dart`, `add_delegates_dialog.dart`, `delegate_providers.dart`, ADR-0115.

## 2026-12-01, [UX] Delegation shows a person by contact name when the user has a contact with that address

- Decision: the person rows of Settings › Delegation (By me, With me and both remove confirmations) every mailbox of the account switcher, my own included, the header of the account menu, the account menu of Settings and the one inside Cozy, the header of Settings, the "Viewing" banner, the account switch loading dialog and the switch failure toasts show the name of the user's contact whose address is exactly that address, with the address below. The name comes from one contact autocomplete query per address on the user's own account, searching the part before `@` (TMail contact search finds a whole address only up to 29 characters, the n-gram limit of its email field, while the part before `@` finds the contact at any length) and keeping only the contact with exactly that address, available as soon as that account has the TMail contact autocomplete capability, without waiting for a screen to register the autocomplete bindings. A failed query is retried, and until it succeeds the row shows the address. With no matching contact, a blank name or no such capability, the row shows the address alone. Avatars, the one of the mobile mailbox drawer included, take their initial from the contact name when there is one, else from the address. The loading dialog and the toasts use a name already loaded and otherwise the address, so they never wait for a query.
- Decided by: Dat Vu, in linagora/tmail-flutter#5226.
- Why: an address alone is harder to recognize than a name, and twake-mail-frontend already shows contact names in both places.
- Scope: `delegate_providers.dart`, `account_switcher_sections.dart`, `delegation_person_tile.dart`, `my_delegates_section.dart`, `delegated_to_me_section.dart`, `remove_delegate_dialog.dart`, `standalone_account_avatar_menu.dart`, `account_switcher_avatar.dart`, `workplace_account_switcher.dart`, `compact_account_switcher.dart`, `viewing_owner_banner.dart`, `account_switch_loading_dialog_host.dart`, `account_switch_failure_toast.dart`, `start_on_account.dart`, `show_notification_account.dart`, `mailbox_app_bar.dart`, `profile_setting_icon.dart`, `profile_setting_menu_overlay.dart`, `manage_account_dashboard_view.dart`, `user_information_widget.dart`, `settings_first_level_view.dart`, `setting_user_info_widget.dart`, `cozy_profile_setting_icon.dart`, `navigation_bar_widget.dart`, and the Unicode-aware initials of `string_extension.dart` (`firstLetterToUpperCase`).

## 2026-12-02, [Architecture] Mail saves attachments to Twake Drive through Drive intents

- Decision: Mail saves, finds and organizes attachments in the user's Drive with the Drive UPLOAD, LOOKUP and MOVE intents, never with direct stack calls. Details in ADR-0118.
- Decided by: Quentin Valmori, in linagora/cozy-twakemail#58.
- Why: direct calls need Mail manifest grants on Drive files and references, which were refused.
- Scope: Save to Drive (#4791), `docs/adr/0118-save-attachment-to-drive.md`.

## 2026-12-02, [Architecture] Every Drive intent message goes through one shared router

- Decision: one `DriveIntentMessageRouter` in the `workplace` module receives the messages of every Drive intent, on web and on mobile. Callers register a route per intent ID before the frame loads and remove it on any terminal outcome. Each route has its own origin rule. A message with no route is dropped. The picker registers a route and owns no `window` listener. Each route is bound to its own frame. Mobile WebViews accept only the Drive origin and are cleared on logout. Details in ADR-0119.
- Decided by: Dang Dat, in linagora/tmail-flutter#5233.
- Why: the picker, UPLOAD, LOOKUP and MOVE can be open together, and each extra `window` listener hears the messages of the others.
- Scope: `workplace` module, `docs/adr/0119-drive-intent-message-router.md`, amends ADR-0096.

## 2026-12-02, [Product] Save all and the chip Save share one save queue per email

- Decision: a chip Save and Save all add their files to one queue per email, saved one after another. The Save all button shows from 2 eligible attachments, hides when all are saved, and shows "n/m" while the queue runs. The queue continues after a file failure and stops on full Drive, `403` after one new exchange, or unsupported UPLOAD. It belongs to the conversation view (the thread, or the email when threads are off): leaving it stops the queue where it is, with no toast. Queues of one conversation view run one after another, in start order, so one UPLOAD runs per view. A press on the busy button stops it with a toast. A waiting queue ends with no toast when stopped, or when the running queue stops on full Drive, `403` or unsupported UPLOAD. One toast per queue run, and Organize gets the files saved in that run. Details in ADR-0120.
- Decided by: Dang Dat, in linagora/tmail-flutter#5237.
- Why: two flows on one email would run two UPLOADs at once and end in several toasts. A save cut on leave is resolved by LOOKUP when the email shows again.
- Scope: Save to Drive (#4791), `docs/adr/0120-save-all-to-drive.md`.

## 2026-12-02, [Architecture] Drive LOOKUP is the only source of saved state, results held by one app-level store

- Decision: Mail reads saved state with the Drive LOOKUP intent on opening an email with the `savedtodrive` keyword, which a save sets, before a save queue run and after an unknown save outcome. One app-level store per email owns the save results; running LOOKUPs and saves belong to the conversation view. A file saved without a reference stays saved until the store drops its entry. Details in ADR-0121.
- Decided by: Dang Dat, in linagora/tmail-flutter#5239.
- Why: LOOKUP rules were spread over ADR-0118, and a reference-free save went back to idle on reopen.
- Scope: Save to Drive (#4791), `docs/adr/0121-drive-lookup-saved-state.md`.

## 2026-12-04, [Product] Delegation depends only on the server capability, with no Preferences toggle

- Decision: delegation is on whenever the session has the delegation capability. The Delegation row is no longer listed in Settings › Preferences, and a stored Delegation value is ignored.
- Decided by: Dat Vu, in linagora/tmail-flutter#5023 (T-20).
- Why: the 7-tap reveal kept delegation hidden from users, and a per-device toggle added a second switch on top of the server one without a real need.
- Scope: `delegation_enabled_provider.dart`, `preferences_bindings.dart`, ADR-0114. `DelegationConfig`, `DelegationPreferenceOption` and the experimental reveal plumbing stay, unused, for a later cleanup.



## 2026-12-08, [Infra] The Jenkins PR image is built with plain `docker build` on the default builder

- Decision: replaces the CPU-capped `docker-container` buildx builder of linagora/tmail-flutter#5068: the `Jenkinsfile` builds the PR image with `docker build` on the Docker daemon's default builder, with `DOCKER_BUILDKIT=1` because the `Dockerfile` mounts a BuildKit secret. The CPU cap is dropped.
- Decided by: Rene Cordier.
- Why: each dedicated builder left a running BuildKit container and a state volume on the CI workers, whose cache grew unbounded (44 GB and 13 GB observed).
- Scope: the PR image build of `Jenkinsfile`; the GitHub Actions workflows keep buildx.

## 2026-12-08, [Architecture] A failed session re-read on `accountNotFound` waits 30 s before the next one

- Decision: `accountNotFound` still re-reads the session at once, but after a re-read fails, the next `accountNotFound` re-read waits 30 s. A resume clears the wait. ADR-0114 §Revocation and ended delegations says so.
- Decided by: Dat Vu, in linagora/tmail-flutter#5162.
- Why: while the session endpoint is down, every failing JMAP call reports `accountNotFound` and would start another read of that endpoint.
- Scope: `session_reload_notifier.dart`, `docs/adr/0114-delegated-mailbox-access.md`.

## 2026-12-08, [Product] A composer open in a revoked delegated mailbox closes and is not reopened in `mine`

- Decision: when the shown delegated mailbox leaves the session, the app switches to `mine` and closes every composer open in it. The warning counts them as lost. Recipients, subject, body and quoted mail are not carried over to `mine`.
- Decided by: Dat H. Pham and Dat Vu, in linagora/tmail-flutter#5162.
- Why: the owner revokes access to cut the delegate off from that mailbox's mail. Reopening the composer in `mine` would copy that mail into the delegate's own mailbox and send it from another address. Losing the text being typed is accepted for a revocation, and it avoids the carry-over code and its route wait on mobile.
- Scope: `delegation_ended_coordinator.dart`, `getx_account_switch_dashboard.dart`, `docs/adr/0114-delegated-mailbox-access.md`.

## 2026-12-08, [Architecture] A cleanup keeps unsent mail and drafts of an account listed again while it runs

- Decision: `EndedDelegationStoreImpl.delete` checks, before each step that deletes unsent mail, composer snapshots or notifications, whether a server session read since the cleanup started lists the account again. If so it keeps them, and `CleanupEndedDelegationsInteractor` leaves the account out of the deleted list and the lost count. Any server session read during the delete that lists the account counts, even if a later one omits it again, and `HiveCacheClient.deleteKeysForAccountUnless` checks it again after reading the keys, right before deleting them.
- Decided by: Dat Vu, in linagora/tmail-flutter#5162.
- Why: the earlier check runs before several awaited deletes. If the owner grants access again in that window, the user can open the mailbox and save a draft that the running cleanup would then delete.
- Scope: `ended_delegation_store.dart`, `ended_delegation_store_impl.dart`, `cleanup_ended_delegations_interactor.dart`, `hive_cache_client.dart`, `docs/adr/0114-delegated-mailbox-access.md`.

## 2026-12-08, [Architecture] An accountNotFound error soon after a switch does not hold back the shown mailbox

- Decision: for 30 s after the shown account changes, a session re-read on `accountNotFound` that still lists the shown mailbox does not make its later errors wait for the next resume.
- Decided by: Dat Vu, in linagora/tmail-flutter#5162.
- Why: the error carries no account, so a late failure of the mailbox shown before is taken for the new one. Holding the new mailbox back on it would hide its revocation until the next resume. Carrying the account on every failure would touch every interactor.
- Scope: `session_reload_notifier.dart`, `docs/adr/0114-delegated-mailbox-access.md`.
  
## 2026-12-08, [Architecture] On Android, a shared item is read as a file only when the share plugin copied it into its shared files folder

- Decision: `EmailReceiveManager` checks every Android share before the dashboard sees it. An image, video or file item is kept only when its resolved path is a file directly inside `shared_files`, the cache sub-folder where the share plugin copies shared content. Any other one is marked unreadable. A text item is always literal text and goes into the email body, never looked up on disk, and the plugin reports shared text as text whatever its mime type. The plugin reports its copy of a shared text-format file (.vcf, .ics, ...) as a file. A multi-item share attaches only its files and puts its text and link items, one per line, into the body. Two shared files with the same name get two copies, the second suffixed ` (1)`, and a file shared with a caption brings both. A share still being checked when the dashboard closes is dropped, so a later dashboard never opens a composer for it. When the cache folder cannot be looked up, no file of that share is trusted, and the next share looks it up again. The share plugin reads only `content://` URIs and copies them into `shared_files`. It rejects URIs of the app's own providers, so a share from Twake Mail to itself is unreadable. On Android 15 and later, `MainActivity` sets `requireContentUriPermissionFromCaller` to `read`, so the system refuses a share whose sender cannot read a content URI it passes. iOS shares are unchanged.
- Decided by: Dat Vu.
- Why: the plugin hands over a copy it made of the shared content, so that copy is the only file a share should attach. A path pointing anywhere else, or text that happens to name a file, is not shared content.
- Scope: `email_receive_manager.dart`, `shared_media_file_extension.dart`, `list_shared_media_file_extension.dart`, `handle_receiving_file_sharing_extension.dart`, `setup_email_attachments_extension.dart`, `ComposerArguments.fromContentShared`, the `receive_sharing_intent` ref in `pubspec.yaml`, `MainActivity` in `AndroidManifest.xml`.

## 2026-12-09, [Infra] Mobile CI tunnels go through a self-hosted bore relay

- Decision: the `Run Patrol Mobile Integration Tests` stage of `JenkinsfileMobile` binds the Jenkins secret-text credentials `bore-host` as `BORE_HOST` and `bore-secret` as `BORE_SECRET`, so the bore tunnels from Firebase Test Lab to the agent go through our own `bore server` instead of the public `bore.pub`. `scripts/ci-bore-tunnels.sh` keeps `bore.pub` as its default for local runs.
- Decided by: Rene Cordier.
- Why: `bore.pub` has been down since 2026-12-01 and its maintainer powered the server off (ekzhang/bore #206); it was already browned out to fight abuse (ekzhang/bore #150) and has no uptime promise, so the mobile Patrol build failed on every run. The credentials are bound only around that step, after the `Authorize fork` stage.
- Scope: `JenkinsfileMobile`, `docs/dev/ci-mobile-tunnels.md`.

## 2026-12-09, [Architecture] Save to Drive ships on Android and iOS; each WebView delivers its intent messages to its own host

- Decision: replaces "2026-12-02, Every Drive intent message goes through one shared router". Save to Drive is offered on Android and iOS, not on web. Each UPLOAD, LOOKUP and MOVE WebView on mobile calls its host's `onMessage`, and `DriveIntentProtocol` checks the origin and the intent id. The composer's Drive picker keeps its JS handler. Mobile WebViews accept only the Drive origin and are cleared on logout. Details in ADR-0119.
- Decided by: Dang Dat, in linagora/tmail-flutter#4791.
- Why: on mobile every WebView has its own message channel, so the messages of different intents never mix. Web is left out because Twake Mail React already saves attachments to Drive on web.
- Scope: `workplace` module, `docs/adr/0118-save-attachment-to-drive.md`, `docs/adr/0119-drive-intent-messages-on-mobile.md`, amends ADR-0096.

## 2026-12-09, [Infra] The PR image gets its CPU-capped buildx builder back, whose cache is pruned after every run

- Decision: replaces the 2026-12-08 decision "The Jenkins PR image is built with plain `docker build` on the default builder" (linagora/tmail-flutter#5281): the Jenkins PR image is built again by the capped `tmail-pr-image-q<quota>` builder of linagora/tmail-flutter#5068. At the end of every run that started that build, `post` prunes the whole cache of the builder. The builder itself is not removed. A failed prune does not fail the build.
- Decided by: Rene Cordier, in linagora/tmail-flutter#5286.
- Why: the dev team needs the cap, which keeps the image build from starving the parallel Patrol tests. linagora/tmail-flutter#5281 dropped it because the cache was never pruned and reached 44 GB and 13 GB on Jenkins agents. It is hardly reused between runs. The builder is shared by the jobs of an agent: removing it would break a build in progress, while a prune keeps the cache in use.
- Scope: `Jenkinsfile`.

## 2026-12-02, [Tech] The thread list decides auto-load-more from its laid-out scroll extent, on web too

- Decision: replaces the web row estimate of ADR-0091: after a first page, a failed read, a push refresh, a loaded page, a search result or a browser resize, the thread waits for the next frame and loads one more page only while the list cannot scroll yet (`maxScrollExtent <= 0`) and the server has more. The check is dropped if the controller closed, another folder opened, the list was reloaded, cleared or replaced by a push refresh, the thread no longer owns the search results (a resize can hand them to the mobile layout), or a page is already loading. Web falls back to the row estimate only while the list is not on screen.
- Decided by: Dat Vu, in linagora/tmail-flutter#5216.
- Why: the estimate assumed 40 px rows, shorter than the real rows, so a full first page looked short and every return to a folder sent page 2 again though the list could already scroll.
- Scope: `thread_controller.dart`, `thread_search_execution_observer.dart`.

## 2026-12-03, [Architecture] On web, emails already loaded are kept per account and reopened without a new Email/get

- Decision: on web, the emails fetched with their body values are kept in `emailLoadedCacheProvider`, up to 20, for the shown account only, and dropped on account switch, new dashboard and sign out. Reopening one runs the same transform as a first opening on the kept email instead of fetching it again. The cache holds the server HTML, not the HTML with inline images as base64. Mobile is unchanged. See ADR-0122.
- Decided by: Dat Vu, in linagora/tmail-flutter#5217.
- Why: thread detail cleared the loaded bodies on close, so each reopening fetched the email again, and the kept HTML carried every inline image as base64.
- Scope: `email_loaded_cache.dart`, `email_loaded_cache_provider.dart`, `get_email_content_interactor.dart`, `single_email_controller.dart`, `thread_detail_controller.dart`.

## 2026-12-10, [Architecture] One shared cache of identities per account, in Riverpod

- Decision: an account's identities live in `accountIdentitiesProvider`, a keep-alive Riverpod family keyed by account. The dashboard, the email view, the composer, the identity creator and Settings › Identities read it through the `AccountIdentitiesSource` bridge registered in GetX. A read reuses the cached answer or the load already running, so each account's identities are requested once. Settings refreshes the cache after it changes an identity, and the dashboard refreshes it again when Settings closes, so a failed refresh there leaves no stale list. A failed load keeps the last answer, a reader that joins a failing load gets that answer, and the next read after a failed load requests the identities again. A reader drops an answer that arrives after the shown account changed. A new dashboard clears the cache. The bridge is the second exception to the frozen `appProviderContainer` rule of ADR-0092. The composer no longer receives identities through `ComposerArguments`.
- Decided by: Dat Vu, in linagora/tmail-flutter#5266.
- Why: every opened email and every composer requested `Identity/get` again, and the dashboard kept its own copy of the list. One cache per account removes the repeated requests and keeps this state out of `MailboxDashBoardController`.
- Scope: `account_identities_notifier.dart`, `riverpod_account_identities_source.dart`, `mailbox_dashboard_controller.dart`, `single_email_controller.dart`, `setup_list_identities_extension.dart`, `identities_controller.dart`, `identity_creator_controller.dart`.

## 2026-12-08, [Product] Team mailbox folders take sub-addresses, changed by their managers

- Decision: a folder of a team mailbox offers subaddressing on the team mailbox's address, as a personal folder does on the user's: mail sent to `team+Folder@domain` lands in it, where the detail is the folder's path under the team root, from server names (not translated ones) joined with `.`. Every team folder qualifies except the team root, its first-level system folders and any Templates folder. A manager (the user's entry in `rights` holds `a`) gets "Allow subaddressing", or "Disallow subaddressing" and "Copy subaddress". A member gets only "Copy subaddress", and only when `anyone` holds `p`. Nothing is offered when the server does not advertise `subaddressingSupported`. Folders shared through ACL (`Delegated[...]` namespace) stay without subaddressing. A personal folder's detail also comes from server names, from its top-level folder down (`INBOX.Reports`), so the UI language never changes the address, and a folder with an unknown ancestor gets no address. No subaddressing is offered, personal or team, when a name in that path has a character other than ASCII letters, digits and ``!#$&'*/=?^_`{|}~-``, or when a folder in that path is unknown. A manager can still disallow such a folder if subaddressing is already allowed on it.
- Decided by: Dat Vu, in linagora/tmail-flutter#5280, following twake-mail-frontend 0.20.0.
- Why: James delivers `team+Folder@domain` to the team folder, and only a manager may change, or even see, the `anyone` rights of a team folder. A Templates folder is never offered because the composer trusts its content as the user's own templates. Tested on a local James with the `SubAddressing` mailet: a name with a space or `@` is refused at RCPT (553) and quoting the local part sends the mail to `address-error`, a `+` in the name lands the mail in INBOX, accented names are refused since James does not offer SMTPUTF8, and `#`, `!`, `_`, `-` are delivered to the folder. Both James sub-addressing mailets URL-decode the detail, so `%` would send `50%` to the error processor and `Q%41` to a folder named `QA`.
- Scope: web and mobile folder menus (sidebar and folder search). `presentation_mailbox_extension.dart`, `subaddressing_access.dart`, `mailbox_widget_mixin.dart`, `mailbox_tree.dart`, `handle_mailbox_action_type_extension.dart`.

## 2026-12-07, [Architecture] Mail mints blob access only for an account that lists the capability, and keeps HTTP failures for the shared error handling

- Decision: `UnauthenticatedBlobAccess/set` is used only when the account itself lists `com:linagora:params:jmap:unauthenticated:blob:access`; the session-level entry alone is not support. The endpoint comes from the account entry, and from the session entry when the account lists an empty object. Connectivity failures and the 15 s call timeout become `BlobAccessTimeout`. HTTP failures leave the API as `DioException` and go through `RemoteExceptionThrower` in `BlobAccessDataSourceImpl`, so a 401 signs the user out like any other JMAP call.
- Decided by: Dang Dat, in linagora/tmail-flutter#5273.
- Why: reading the session capability first would offer minting on a delegated account the server does not serve (ADR-0114). The endpoint template carries `{accountId}`, so the session entry is server-wide, like `downloadUrl`.
- Scope: `unauthenticated_blob_access_api.dart`, `blob_access_datasource_impl.dart`, `blob_access_providers.dart`.

## 2026-12-09, [Product] Save to Drive from a delegated mailbox saves to the viewer's Drive

- Decision: in a delegated mailbox, Save to Drive is gated on the delegated account's blob access capability, but the files go to the Drive of the signed-in user: the Workplace FQDN comes from the viewer's OIDC claim or the ecosystem fallback for the viewer's address, never from the mailbox owner.
- Decided by: PM, in linagora/tmail-flutter#5287.
- Why: the viewer can only reach their own Workplace. Mail React does the same (`PlatformProvider` resolves the Workplace from the signed-in session while `accountId` follows the delegated view).
- Scope: Save to Drive (#4791), `save_to_drive_availability_provider.dart`, ADR-0118.

## 2026-12-09, [Architecture] The composer keeps the "Send anonymously" flag in GetX Rx, next to its other send options

- Decision: `ComposerController.isSendingAnonymously` is an `RxBool`, like `hasRequestReadReceipt` and `isMarkAsImportant`. Its logic lives in `team_mailbox_sender_extension.dart`. The three send options move to Riverpod together when the composer is migrated.
- Decided by: Dat Vu, in linagora/tmail-flutter#5279.
- Why: the controller reads and writes the flag outside the widget tree, where it has no `ref`: the default from server settings, restoring a draft, a reload snapshot or a queued email, the reset on an identity change, and building the request for every send, draft save, auto-save and reload snapshot. A Riverpod family per composer would make the controller read a container, which ADR-0092 forbids outside its recorded exceptions. A third exception for one flag would only move the debt.
- Scope: `composer_controller.dart`, `team_mailbox_sender_extension.dart`, `setup_email_request_read_receipt_flag_extension.dart`, `setup_email_content_extension.dart`.

## 2026-12-09, [Architecture] The server settings of the signed-in user are read once and shared through a 5-minute cache

- Decision: the dashboard, Preferences and the composer share one `ServerSettingsCacheNotifier`. A reader reuses settings younger than 5 minutes for the same account and fetches them otherwise. Saving the language clears the cache.
- Decided by: Dat Vu, in linagora/tmail-flutter#5279.
- Why: the composer needs the settings for its read receipt and anonymity defaults, and fetching them for every new composition costs a round trip on mobile. Five minutes lets a change made on another device show up without a reload. GetX controllers reach the cache through one bridge, the second exception to the frozen `appProviderContainer` rule.
- Scope: `server_settings_cache_notifier.dart`, `server_settings_cache.dart`, `server_settings_cache_bindings.dart`, `docs/adr/0123-shared-server-settings-cache.md`, `docs/adr/0092-upgrade-flutter-riverpod-3.md`.

## 2026-12-12, [Architecture] The savedtodrive keyword is sent whatever the mailbox rights; the server decides

- Decision: after a Save to Drive the app sets the `savedtodrive` keyword with `Email/set` without checking `maySetKeywords` first. A refusal (a per-email SetError, or a method error other than serverFail and serverUnavailable) is logged as a warning and not retried. Any other failure is retried once at once and again on the next save of that email.
- Decided by: Dang Dat and Dat H. Pham, in linagora/tmail-flutter#5294.
- Why: an email can sit in several mailboxes with different rights, and the email shown in thread detail carries none, so a client check would skip writes the server accepts.
- Scope: `drive_save_session_notifier.dart` (`_markEmailSaved`).

## 2026-12-09, [Product] In a delegated view, "Send anonymously" and its default follow the signed-in user

- Decision: the composer offers "Send anonymously" whenever the selected identity is a team mailbox of the shown account, delegated or not. Its default comes from the signed-in user's own `team-mailbox.send.anonymously` setting. The read receipt default still applies only in the user's own view.
- Decided by: Dat Vu, in linagora/tmail-flutter#5279.
- Why: James accepts only the signed-in user as Sender, in every view, so the choice to hide that name belongs to that user. The preference stays in Settings, which a delegated view hides.
- Scope: `setup_email_request_read_receipt_flag_extension.dart`, `team_mailbox_sender_extension.dart`.

## 2026-12-14, [Product] A send from a team mailbox waits for the anonymity default

- Decision: when the user sends from a team identity before their settings have loaded and has not toggled "Send anonymously", the send waits for the settings read, at most 10 seconds. If that read fails or takes longer, the email goes out as the toggle shows, with the user as Sender. Picking another From while a draft loads applies that identity's default, and the draft's anonymity no longer replaces it.
- Decided by: Dat Vu, in linagora/tmail-flutter#5303.
- Why: a quick send otherwise named the user as Sender although their setting says to hide them. The composer shows the "Sent by" row, so a failed read still sends what the user saw.
- Scope: `team_mailbox_sender_extension.dart`, `composer_controller.dart`, `setup_email_request_read_receipt_flag_extension.dart`.

## 2026-12-14, [UX] The add delegates dialog enables Add only for typed text it would accept

- Decision: Add stays disabled while the typed text is not a whole address, or is one the dialog refuses (another domain, a team mailbox, the user's own address, a current delegate). Such an address shows its reason under the field as soon as it is typed, not only after Add, and again when the team mailbox list loads after it was typed. Partial text, and a domain that may still grow into the user's own one, show nothing until Enter. With chips picked, text that is not an address also keeps Add disabled, because Add picks the typed text first.
- Decided by: Dat Vu, in linagora/tmail-flutter#5317.
- Why: Add was enabled for any text, so a tap only led to an error. Gating it on the same check the Add handler runs keeps the button and the handler in agreement.
- Scope: `add_delegates_form.dart`, `add_delegates_notifier.dart`, `add_delegates_dialog.dart`, ADR-0115.

## 2026-12-15, [Product] A Drive size mismatch is kept in the results store until the entry is dropped

- Decision: a save that ends in a size mismatch is stored as `BlobSizeMismatchResult`. A LOOKUP hit for that file keeps the chip idle while the email's entry is stored. After the entry is dropped (5 min after its last write while no conversation view shows the email), LOOKUP shows the wrong file as saved. A collapsed email counts as not shown.
- Decided by: Dang Dat and Dat H. Pham, in linagora/tmail-flutter#5321.
- Why: without the stored mismatch, the LOOKUP that follows would show the wrong file as saved at once. Keeping it longer would need a persistent store, which ADR-0121 does not have.
- Scope: `blob_drive_result.dart`, `lookup_answer_batch.dart`, `drive_save_session_notifier.dart`, ADR-0118, ADR-0121.

## 2026-12-09, [Architecture] Every feature registers what a logout clears; logout itself lists no feature

- Decision: a `SessionEndRegistry` runs prepare handlers (before the server sign-out, filtered by trigger: user sign out or account switch) and teardown handlers (after it, for every way a session ends, by stage: session, observability, storage, close). Each handler lives in the feature that owns the state; `SessionEndBindings` is the one list of handlers and the only session-end code handed the provider container. A failing handler is logged and never stops the others. `TwakeAppManager` owns the OIDC user info and publishes its Workplace FQDN; only the ecosystem handlers write the Drive attachment setting. Details in ADR-0124.
- Decided by: Dat H. Pham.
- Why: logout cleared session state in four places, so a logout without a widget context never ended the account switch session, the ecosystem state was cleared only on dashboard dispose, and a `/userInfo` failure turned the Drive attachment setting back on. Each new piece of session state meant editing `BaseController`.
- Scope: `base_controller.dart`, `reloadable_controller.dart`, `twake_app_manager.dart`, `delegation_session_cleanup.dart`, `lib/features/*/session_end/`, `session_end_bindings.dart`, `docs/adr/0124-session-end-registry.md`.

## 2026-12-09, [Architecture] On mobile, a cache clear deletes a box it cannot clear

- Decision: every cache manager `clear()` uses `clearAllDataOrDeleteBox`, except the recent search and recent login managers, which still only clear their box. So this applies to logout and to every other clear (pull-to-refresh, thread state reset, `clearAllEmailAndStateCache`, the Hive upgrade steps apart from the recent search clear, FCM `clearAllStateToRefresh`). On mobile, when clearing fails, the box file is deleted and recreated empty on its next open. On web the clear error is thrown as a `CacheBoxClearException` naming the box, without deleting: an IndexedDB delete waits until every other tab closes the database, which Hive never does, so logout would hang. The logout cache handler waits for every box, even after one failed, and fails only when a box could be neither cleared nor deleted, with a `CacheClearException` naming every such box, so the registry logs the data left on disk. The Sentry configuration and user boxes are the exception: `clearSentryConfiguration` logs their failure itself and the cache handler does not fail. Hive is still closed afterwards. Details in ADR-0124.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5302.
- Why: the clears swallowed their errors, so a corrupt box (a torn write) kept the previous account's data on disk with nothing reported, and returning on the first failure let `closeHive` run under clears still in progress.
- Scope: `hive_cache_client.dart`, `caching_manager.dart`, `cache_session_teardown.dart`, every cache manager `clear()`. This includes the recovery of an unreadable token box in `token_oidc_cache_manager.dart`, which before deleted the box on every platform when clearing failed: on web a box that cannot be cleared is now only logged, and the user still signs in again.

## 2026-12-14, [Architecture] A logout clears as much as it can and never leaves more data on disk than before the session-end registry

- Decision: the stored credentials are deleted in the `storage` stage, alongside the caches, language and WebView data, so a credential delete that never ends no longer holds back the rest; the `credentials` stage is removed. The recovery of an unreadable token box deletes the box on every platform again, web included. This replaces, for the token box only, the scope line of the 2026-12-09 entry "On mobile, a cache clear deletes a box it cannot clear". Details in ADR-0124.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5302.
- Why: once a user logs out, as much of the account's data as possible must go. Tests pinning the logout before the registry showed two places where the registry left more on disk: the caches waited for the credential delete, and on web an unreadable token box was kept.
- Scope: `session_end_handler.dart`, `credentials_session_teardown.dart`, `session_end_bindings.dart`, `token_oidc_cache_manager.dart`, `test/features/base/logout_regression_test.dart`.

## 2026-12-16, [Architecture] The delegated send mode lives in Riverpod and the composer keeps a snapshot of it

- Decision: in a delegated mailbox, the owner's rule (`delegatedSendAsProvider`), the delegate's remembered "Send on behalf" choice (`sendOnBehalfChoiceProvider`, keyed and stored in SharedPreferences per user and owner address, so a session reload keeps it) and the writer identity are combined by `delegatedSendModeProvider`. The composer UI watches it through `ComposerSendModeBuilder`. `ComposerController` holds only a plain `DelegatedSendMode?` snapshot, filled by the `DelegatedSendModeListener` bridge widget with `listenManual`, for the request it builds off the tree (send, draft, auto-save, reload snapshot). The composer holds one plain field, a `DelegatedSendModeTracker` set once in `onInit` before the first frame: it keeps the mailbox that keys the providers, the last mode the bridge hands over and the wait before Send, so `ComposerController` adds no Rx, no `Obx` and no send-mode logic. Its widgets get only the mailbox and a callback, never the controller. `isSendingAnonymously` stays Rx as decided on 2026-12-09.
- Decided by: Dat Vu, in linagora/tmail-flutter#5326.
- Why: the choice is shared live by every open composer and survives a restart, which per-controller Rx state cannot do. The bridge follows ADR-0092, so the controller never reads a container. When the rule is unknown at send time, the send waits at most 10 seconds and then sends on behalf, which never claims more than the delegate may.
- Scope: `delegated_send_mode_provider.dart`, `delegated_send_mode.dart`, `delegated_send_mode_listener.dart`, `delegate_sender_extension.dart`, `composer_controller.dart`, `composer_view.dart`, `composer_view_web.dart`.

## 2026-12-16, [UI] The composer of a delegated mailbox always shows From, and a locked "Sent by" shows the bare address

- Decision: a composer writing from a delegated mailbox always shows the From row, as it does for a team identity. The "Sent by" row shows only the writer's address. It carries a lock when a team or the mailbox owner sets it, and no lock when the delegate picked "Send on behalf" from More. While the owner's rule is still loading, the row already shows the locked on-behalf line, the way Send goes out if the rule never comes. The row uses the label and address text of the To row, and the email view draws its "Sent by" line like its To line.
- Decided by: Dat Vu, in linagora/tmail-flutter#5326.
- Why: mail from a delegated mailbox goes out in the owner's name, so the user must see whose name before sending. The lock tells a line the user cannot change from one they can. This matches the reference web client.
- Scope: `team_mailbox_sender_extension.dart`, `session_delegation_extension.dart`, `sent_by_composer_widget.dart`, `delegate_sender_extension.dart`, `delegated_send_mode.dart`, `email_sent_by_line.dart`, `email_recipient_line_styles.dart`.

## 2026-12-16, [UI] A delegate row in Settings puts "Send as me" on the name line from 480 px wide

- Decision: in Settings › Delegation, a delegate row at least 480 px wide (the width grows by how much the system enlarges body text, read at 14 px since Android 14+ scales large sizes less) shows the name, then "Send as me" with its switch, then remove, on one line. The switch takes at most a third of that row, so a long label wraps. A narrower row puts the switch below the name and keeps remove on the name line.
- Decided by: Dat Vu, in linagora/tmail-flutter#5326.
- Why: the one-line row matches the reference web client, but on a phone it would leave too little room for the name and address.
- Scope: `my_delegates_section.dart`, `switch_label_button_widget.dart`, `delegate_send_as_switch.dart`.

## 2026-12-16, [UX] Settings › Delegation keeps a stale list on screen only after a "Send as me" change

- Decision: when a reload of My delegates fails, the section shows the error with Retry. Only the reload that follows a "Send as me" change the server accepted keeps the list on screen, with the new switch value. After an add or remove, the list the request re-read is shown only if no other list was shown since its dialog opened, otherwise the list is read again.
- Decided by: Dat Vu, in linagora/tmail-flutter#5338.
- Why: a failed reload after an add, a remove or a Retry left an outdated list that looked current, and an older re-read could hide a change shown meanwhile. After a "Send as me" change the shown list is known to match the server.
- Scope: `my_delegates_notifier.dart`, `my_delegates_section.dart`.

## 2026-12-16, [Tech] The delegated Sender is my own address and an outdated send-as answer triggers a reload

- Decision: the `Sender` of a delegated send is the signed-in user's address from the session (`ActiveAccount.writerEmailAddress`), named after their own identity unless that name only repeats the address. When the session names no address of the user, no `Sender` is sent (never the bare username), so the server decides. Send waits for the owner's rule and the team anonymity default at the same time. When the list changes in Settings (another send-as change, an add or a remove) while a send-as change runs, that change reads the list again instead of showing the list it re-read. The owner's rule is read once and retried at most twice when it fails.
- Decided by: Dat Vu, in linagora/tmail-flutter#5326.
- Why: a username that is not an address would make the server refuse the `Sender`, a late answer would put back a permission or a delegate the user already changed, and a server that keeps failing should cost three reads per composer, not ten.
- Scope: `active_account.dart`, `delegated_send_mode_provider.dart`, `delegated_send_mode_tracker.dart`, `my_delegates_notifier.dart`, `delegated_send_as_provider.dart`.

## 2026-12-16, [UI] The "Viewing" chip says whose name mail sent from a delegated mailbox goes out in

- Decision: the tooltip of the "Viewing [owner]" chip says that mail sent from the delegated mailbox goes out as the owner, or on their behalf when the server has `sendAsSupported` and the owner set `sendAs` to false. The delegate's own "Send on behalf" choice does not change it, and a failed or pending read says "as the owner".
- Decided by: Dat Vu, in linagora/tmail-flutter#5326.
- Why: the user should know before writing which name their mail carries. The text and the rule match the reference web client's mailbox banner, translations included.
- Scope: `viewing_owner_banner.dart`, `app_localizations.dart`, `intl_*.arb`.

## 2026-12-17, [Product] "Send anonymously" is not offered while sending on behalf of a delegated mailbox's owner

- Decision: replaces part of the 2026-12-09 decision on "Send anonymously" in a delegated view. The composer offers "Send anonymously" for a team identity only while it does not send on behalf of the owner, in the More menu, the web toolbar menu and the tablet bar. The flag keeps its value and applies again once sending on behalf stops.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5339.
- Why: on behalf, the signed-in user is the `Sender` whatever the identity, so the option could be ticked but changed nothing.
- Scope: `delegate_sender_extension.dart`, `handle_open_context_menu_extension.dart`, `composer_view.dart`, `composer_view_web.dart`.

## 2026-12-17, [Tech] Each composer of a delegated mailbox reads the owner's send-as rule again

- Decision: when a composer opens in a delegated mailbox, it invalidates `delegatedSendAsProvider` for that mailbox, so the owner's rule is read again even while the "Viewing" chip keeps the provider alive. Until the new answer comes, the composer uses the rule already read.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5339.
- Why: the chip watches the rule for as long as the mailbox is open on desktop, so without this a rule the owner changed meanwhile would never reach a new composer, and a revoked send-as would only fail on the server.
- Scope: `delegated_send_mode_listener.dart`, `delegated_send_as_provider.dart`.

## 2026-12-17, [Tech] A retried send-as read stays pending, and an anonymous team draft keeps no Sender while sending on behalf

- Decision: while `delegatedSendAsProvider` retries a failed read, `delegatedSendModeProvider` keeps the rule pending and falls back to on-behalf only once the last retry fails. "Send anonymously" follows the mode the Sent by row shows, so it is hidden while the rule is pending, and an open More menu checks the mode again when the item is tapped. A draft saved from a team identity with "Send anonymously" on carries no `Sender`, even while sending on behalf, so reopening it restores the choice. Send reads the recipients with the subject and body, before it waits for the send rules.
- Decided by: Dat Vu, in linagora/tmail-flutter#5339.
- Why: a Send already waiting went out on behalf before a retry could allow sending as the owner, the menus offered anonymity while the Sent by row showed the on-behalf fallback, and a reopened draft read the writer's `Sender` as "not anonymous".
- Scope: `delegated_send_mode_provider.dart`, `delegate_sender_extension.dart`, `handle_open_context_menu_extension.dart`, `composer_controller.dart`.

## 2026-12-14, [Product] The AI options say what they send, and link to the privacy notice

- Decision: in Settings > Preferences, the AI label categorisation option says that every incoming email, with its content, is sent to the AI service of the organisation, and AI Scribe says that the selected text is sent there when it runs on a selection, and the whole email being written, quoted messages included, when it is opened from the composer toolbar, in every shipped locale. When the `privacyNoticeUrl` key of `.well-known/linagora-ecosystem`, or else `PRIVACY_NOTICE_URL` in `env.file`, is an absolute http(s) URL, both options link to it as "How your data is processed", opened in a new tab on web and in the browser on Android and iOS, and the link's accessible name says where it opens. Any other value is dropped with a warning in the log, and no link is shown. The ecosystem key comes first because Android and iOS bundle `env.file` at build time, so it is the only per-deployment source a store build reads. `env.file` stays as a web fallback. Showing the AI provider name and a notice the first time Scribe is used are out of scope. Same behaviour as the React web app (Crash--/twake-mail-frontend#1333).
- Decided by: hoangdat, in linagora/tmail-flutter#5315.
- Why: the options turned on processing of the user's and their correspondents' emails by an AI service without saying so. The privacy notice, and the provider it names, differ from one deployment to the next, so the link is a deployment setting.
- Scope: `app_config.dart` (`privacyNoticeUrl`), `privacy_notice_url.dart`, `privacy_notice_url_provider.dart`, `privacy_notice_ecosystem_handler.dart`, `linagora_ecosystem.dart`, `preference_option.dart`, `preference_options.dart`, `preferences_option_item.dart`, `app_localizations.dart` and the shipped `.arb` locales, `env.file`, `docs/configuration/privacy_notice_configuration.md`.

## 2026-12-18, [Tech] A folder refresh asks only for the properties the server says it updated

- Decision: the `Mailbox/get` of the updated folders refers to the `updatedProperties` of `Mailbox/changes` instead of listing every property. When the answer cannot be merged (a folder missing from the cache, or ids only), the same changes are asked again with every property. `JMAP_UPDATED_PROPERTIES_ENABLED=false` in `env.file` always asks for every property; missing or empty means enabled. Web only: mobile bundles `env.file` at build time, so it always runs enabled.
- Decided by: Benoit Tellier.
- Why: most refreshes only change counters, and the server reads the parent of each folder to answer `parentId`. The properties were listed for Stalwart (linagora/tmail-flutter#2315), which answers the ids only when `updatedProperties` is null: the setting saves it the second request.
- Scope: `mailbox_repository_impl.dart`, `app_config.dart`, `env.file`.

## 2026-12-18, [UX] Android Back on the dashboard leaves a dialog open when the dialog refuses to close

- Decision: when the dashboard handles Android Back while a popup route is open, a route whose `PopScope` refuses the pop stays open and handles Back itself. Every other popup route closes, menus and bottom sheets included. This covers every dashboard dialog: the visible Drive MOVE, the Drive oversize dialog, the label modal and web `showDialog` dialogs.
- Decided by: Dang Dat and Dat H. Pham, in linagora/tmail-flutter#5341.
- Why: Drive hides the MOVE Close while a move runs, and closing it on Back would cancel a move Drive has not finished. A dialog that refuses to close is not closed behind its back.
- Scope: `route_navigation.dart` (`popBackOrLetDialogHandleIt`), `mailbox_dashboard_controller.dart` (`onBackButtonInterceptor`).

## 2026-12-21, [UX] The Drive MOVE dialog has no host Close once Drive is ready

- Decision: the MOVE WebView is full screen. Mail shows its own Close only while Drive's page loads, until `ready`. After `ready`, Drive's cross and Cancel are the exits, and Android Back closes the dialog only while Drive shows its cross; it is refused after `hideCross`. On iOS, a Drive page that stops responding after `ready` leaves no exit until the app is closed. A renderer loss still fails the intent and closes the dialog.
- Decided by: Dang Dat, in linagora/tmail-flutter#5342.
- Why: Drive's MOVE page draws its own cross and Cancel, and its move-intent docs ask hosts not to add a close that bypasses its `hideCross` guard while a move runs. A host Close would duplicate the cross and could cancel a move Drive has not finished.
- Scope: `drive_intent_web_view_modal_mobile.dart`, ADR-0118, #5261.

## 2026-12-22, [Architecture] Mobile ignores a signed-out session's auth error on the sign-in pages

- Decision: on mobile, a `BadCredentialsException` or `RefreshTokenFailedException` that reaches the shared urgent handler on the login or Twake welcome page while no credentials are set is reported to Sentry with `will_logout=false` and ignored: no forced logout, no re-route. The Twake welcome page's own session load is never ignored, and the login page handles its own, so a rejected sign-in still logs out. Web is unchanged.
- Decided by: Dang Dat, in linagora/tmail-flutter#5343.
- Why: a late 401 from the session that just signed out re-routed to the sign-in page and reset it mid sign-in. ADR-0107's forced logout on a dead refresh token still holds for every live session.
- Scope: `base_controller.dart`, `twake_welcome_controller.dart`, ADR-0107.

## 2026-12-22, [Architecture] Mail reuses the Drive token across Workplace calls

- Decision: Mail keeps the last exchanged Drive token in memory for one Drive server and reuses it for every bearer call. A token Drive refuses (`403` on `/intents`, `400` `Expired token` or `Invalid JWT token` elsewhere) is dropped, one exchange replaces it and the refused request is sent again once. `WorkplaceAccessModeRunner` owns the token, `WorkplaceRequestExecutor` catches refusals, and every session end clears it through the session-end registry. Details in ADR-0125.
- Decided by: Dang Dat, in linagora/tmail-flutter#5344.
- Why: each action runs its own exchange. With reuse a session costs one exchange until Drive refuses its token, and the exchange response gives no lifetime to cache by.
- Scope: `workplace_access_mode_runner.dart`, `workplace_request_executor.dart`, `session_end_bindings.dart`, `drive_token_session_teardown.dart`, ADR-0125, amends ADR-0108, ADR-0118, ADR-0120.

## 2026-12-22, [UI] Japanese dates are written year first, with a 24-hour time

- Decision: when the app language is Japanese, the date of an opened email, the printed email, the calendar event card and the vacation banner read `2026年12月7日 15:04`, without the year in an opened email of the current year, and with the weekday as `2026年12月7日(月)` on the event card. Other languages keep their formats.
- Decided by: Dat H. Pham, in linagora/tmail-flutter#5275.
- Why: these places use fixed day-first or month-first patterns, which gave `07 12月, 03:04 午後` in Japanese.
- Scope: `japanese_date_pattern.dart`, `japanese_date_locale.dart`, `datetime_extension.dart`, `calendar_event_extension.dart`, `vacation_response_extension.dart`, `received_time_builder.dart`.

## 2026-12-22, [UX] A later save toast replaces the one on screen

- Decision: the toast of a later save queue run replaces the one on screen, and its Organize with it. Details in ADR-0120.
- Decided by: Dang Dat, in linagora/tmail-flutter#5358.
- Why: delaying a result, or moving another email's files, is worse than losing a shortcut to files that stay saved.
- Scope: `docs/adr/0120-save-all-to-drive.md`.

## 2026-12-22, [Tech] The recovery LOOKUP waits for the app to be in the foreground

- Decision: the recovery LOOKUP of an unknown save outcome starts no earlier than 15 s after the UPLOAD dispatch, and only once the app is in the foreground. Details in ADR-0121.
- Decided by: Dang Dat, in linagora/tmail-flutter#5360.
- Why: a LOOKUP cut in the background gets no answer, which returns the chip to idle although Drive may hold the file.
- Scope: `drive_lookup_session_notifier.dart`, ADR-0121.

## 2026-12-23, [Tech] A failed Drive picker carries the message and status Drive sent

- Decision: the PICK and MOVE intents build the same error from Drive's `error` answer, with its `message` and `status`. Each intent maps done, failure and cancel to its own result through `DriveIntentOutcomes`. A PICK `done` whose `document` is not a list fails the picker, which used to stay open. The text of the picker's failure toast does not change.
- Decided by: Dang Dat, in linagora/tmail-flutter#5257.
- Why: without the detail a picker failure in the logs does not say what Drive refused.
- Scope: `drive_intent_outcomes.dart`, `drive_intent_message_handler_mixin.dart`, amends ADR-0096.

  ## 2026-12-23, [Architecture] Each oversize upload checks the Drive token first

- Decision: before each file, the oversize upload sends `GET /settings/capabilities`, so a stale Drive token is refused and renewed on a small request.
- Decided by: Dang Dat, in linagora/tmail-flutter#5372.
- Why: the stack refuses a token before it reads the body, and a large upload can then end as a connection error with no response, which keeps the stale token. Raised by dab246 in review.
- Scope: `upload_drive_file_interactor.dart`, ADR-0125.

## 2026-12-23, [UX] After a failed save in the background, the queue waits for the foreground

- Decision: when a file fails while the app is in the background, the save queue starts the next file only once the app is in the foreground. A file saved in the background lets the queue continue. Details in ADR-0120.
- Decided by: Dang Dat, in linagora/tmail-flutter#5360.
- Why: the next file would fail in the background the same way.
- Scope: `drive_save_session_notifier.dart`, ADR-0120.

## 2026-12-23, [UX] A visible app without focus counts as in the foreground for Drive saves

- Decision: the save queue and the recovery LOOKUP wait only while the app is not visible. A visible app without focus, as in Android split screen, does not hold them. Details in ADR-0120 and ADR-0121.
- Decided by: Dang Dat, in linagora/tmail-flutter#5360.
- Why: a visible app keeps running, so waiting for focus would stall the queue until the user taps the app.
- Scope: `foreground_gate_provider.dart`, ADR-0120, ADR-0121.

## 2026-12-24, [Infra] Drive integration tests start signed in, on a trimmed test stack

- Decision: every Drive integration test except the smoke test starts from an OIDC session and the Save to Drive preference seeded before the app mounts. The smoke test signs in, out and in again through the browser. The test stack starts only the services a test calls, Cozy installs a Mail stub that carries the manifest permissions of the pinned Mail app, and the CI job caches the Drive clones and builds but not the Gradle home.
- Decided by: Dang Dat, in linagora/tmail-flutter#5376.
- Why: the browser login and the unused services add to the job runtime without covering more. Cozy scopes the Drive token to the Mail manifest permissions, so the stub keeps them. The Gradle cache takes 2.8 GB of the 10 GB repository quota, the Drive downloads about 18 MB.
- Scope: `.github/workflows/drive-integration-tests.yaml`, `scripts/drive-integration-test/`, `integration_test/**/drive/**`, `integration_test/utils/drive_session_seed.dart`.

## 2026-12-24, [UX] A Drive save iOS cuts before sending says Drive could not be reached

- Decision: when iOS background time runs out before the data is sent, the file ends as not saved with "Could not reach Drive". A cut after the data was sent ends it as not confirmed. Details in ADR-0120.
- Decided by: Dang Dat, in linagora/tmail-flutter#5360.
- Why: the user stopped nothing, so the failure needs a message.
- Scope: `drive_save_session_notifier.dart`, ADR-0120.

## 2026-12-24, [UX] A failed Drive session in the background holds the next email

- Decision: when a Workplace session fails while the app is in the background, the next email's save queue starts only once the app is visible. Details in ADR-0120.
- Decided by: Dang Dat, in linagora/tmail-flutter#5360.
- Why: the next email would fail in the background the same way.
- Scope: `drive_save_session_notifier.dart`, ADR-0120.

## 2026-12-24, [UX] A mobile save that fails while offline says the attachment could not be got

- Decision: a Save to Drive blob URL mint that ends in `NoNetworkError` ends the file as not saved with "Could not get the attachment, try again". Other urgent errors stay silent.
- Decided by: Dang Dat, in linagora/tmail-flutter#5381.
- Why: the shared handling shows nothing for a lost network on mobile, and a failed save needs a message. Save to Drive is off on web.
- Scope: `drive_save_upload.dart`.

## 2026-12-18, [Product] A restricted distribution email can be read and answered but not forwarded, printed or edited as new

- Decision: an account has restricted distribution when its labels hold one whose keyword is `dr`, compared without case. An email with the `dr` keyword is then restricted: Forward, Print and Edit as new email are gone from the reading view, the thread detail, the email menus, the keyboard shortcuts and the PDF preview of its attachments, and a banner tells why once the account is known to have the `dr` label. Reply, Reply all and Download as EML stay. Each email of a thread is judged on its own keywords. It fails closed: while the labels of the account are not loaded or failed to load, an email with `dr` is restricted. A failed load is retried 10 times, then the status stays unknown until the next pushed label change or return to the screen. A reload keeps only a known `dr` label, any other status reads as unknown until it answers. The labels are read per account whatever the label setting says, and read again on each pushed label change and each return of the app to the screen. Without the labels capability nothing of it shows.
- Decided by: chibenwa, in linagora/tmail-flutter#5263, following the contract of the React client (Crash--/twake-mail-frontend#1252).
- Why: a restricted message must stay among the people of its conversation. Showing Forward for a moment while the labels load would already break that promise.
- Scope: `restricted_distribution.dart`, `restricted_distribution_providers.dart`, `single_email_controller.dart`, `email_action_reactor.dart`, `email_more_action_context_menu_mixin.dart`, `email_action_controller.dart`, `label_change_listener.dart`, `email_view.dart` and its app and bottom bars. The composer, the labels and the answers follow in later changes of the same issue. See ADR-0126.

## 2026-12-28, [UI] The restricted distribution banner is neutral and stands above the subject

- Decision: the banner shows a lock and one sentence on a neutral fill, above the subject, or above the sender for the later emails of a thread. It replaces the teal info alert with a title that stood under the sender.
- Decided by: Dat Vu, from the Restricted distribution design.
- Why: the reader learns what they may not do before reading the message.
- Scope: `restricted_distribution_banner.dart`, `email_view.dart`. When the banner shows is unchanged.

## 2026-12-15, [Product] The sender can restrict the distribution of a new email from the composer

- Decision: the composer More menu offers Restricted distribution on web, mobile and tablet once the account is known to have the `dr` label, and also while its own email is restricted, so the option stays reachable to turn it off. A lock chip next to the subject shows that it is on, also while the labels load or fail to load. The account turning out to lack the `dr` label is not an edit of the draft. A restricted email is sent and saved as a draft with the `dr` keyword and the header `X-Twake-Restricted-Distribution: true`. A draft, an email edited as new, a composer reopened after a reload and an email of the sending queue keep the restriction of their own keywords. Every other composer starts without it.
- Decided by: chibenwa, in linagora/tmail-flutter#5263, following the contract of the React client (Crash--/twake-mail-frontend#1252).
- Why: the reading side only protects an email that already carries `dr`, so the sender needs a way to put it there.
- Scope: `restricted_distribution.dart`, `composer_restricted_distribution_notifier.dart`, `restricted_distribution_composer_extension.dart`, `create_email_request_extension.dart`, `saved_composing_email.dart`, the composer views, bottom bars and More menus. Forced restriction of answers follows in a later change of the same issue. See ADR-0126.

## 2026-12-15, [Architecture] The composer reaches its restricted distribution flag through a GetX bridge to Riverpod

- Decision: the flag of each composer lives in `composerRestrictedDistributionProvider`, a keep-alive Riverpod family keyed by composer id, and the composer widgets watch it. `ComposerController` reads and writes it only through `ComposerRestrictedDistributionSource`, registered in GetX by `ComposerRestrictedDistributionBindings`, which hands it `appProviderContainer` once. This is the fifth exception to the frozen `appProviderContainer` rule of ADR-0092.
- Decided by: Dat Vu, in linagora/tmail-flutter#5263.
- Why: the controller sets the flag up when the composer opens (`onReady`) and reads it while it builds the email to send or save, both without a `BuildContext`, so `ProviderScope.containerOf` cannot reach it. Keeping the state in Riverpod rather than a GetX `Rx` field keeps the move off GetX on track.
- Scope: `composer_restricted_distribution_source.dart`, `riverpod_composer_restricted_distribution_source.dart`, `composer_restricted_distribution_bindings.dart`, `main_bindings.dart`, `restricted_distribution_composer_extension.dart`. See ADR-0092.

## 2026-12-28, [UI] A lock icon before the subject shows a restricted composer

- Decision: the composer shows a round lock icon before the subject, with the tooltip "Restricted distribution" on hover or tap. It replaces the lock chip with a text next to the subject of the 2026-12-15 decision on the composer option.
- Decided by: Dat Vu, from the Restricted distribution design.
- Why: the text took up to half of the subject row on a narrow screen.
- Scope: `restricted_distribution_subject_icon.dart`, `subject_composer_widget.dart`, `composer_view.dart`, `composer_view_web.dart`. When it shows is unchanged.

## 2026-12-16, [Product] An answer to a restricted distribution email is forced restricted

- Decision: a reply to an email with the `dr` keyword starts restricted and cannot be made ordinary. Recipients can be removed but not added, the identity adds no Bcc or Reply-To, and Print and Save as template are hidden. A draft of a reply names the answered email in the header `X-Twake-Answering: $answered <emailId>`, and once reopened it stays locked unless that email is read and is not restricted, or the draft answers nothing. An email queued offline keeps what it answers in its queue entry for the same check.
- Decided by: chibenwa, in linagora/tmail-flutter#5263, following the contract of the React client (Crash--/twake-mail-frontend#1252). The header over another way to remember the answered email: Dat Vu.
- Why: an answer quotes the restricted message, so an ordinary reply or a new recipient would take it out of its conversation. The React header keeps drafts compatible between the two clients.
- Scope: `email_answering.dart`, `restricted_distribution_composer_extension.dart`, `draft_answering_composer_extension.dart`, `composer_controller.dart`, `create_email_request_extension.dart`, `setup_email_content_extension.dart`, `sending_email.dart`, `sending_email_hive_cache.dart`, the recipient fields and the composer More menus. See ADR-0126.

## 2026-12-28, [Product] A reopened forward draft is locked like a reply when it forwards a restricted email

- Decision: a restricted draft or queued email whose `X-Twake-Answering` is `$forwarded <emailId>` has the forwarded email read again once reopened. It is released only when that email is read and is not restricted. This replaces the rule that a forward is never locked.
- Decided by: Dat Vu, in linagora/tmail-flutter#5263, to match the React client.
- Why: the app never offers Forward for a restricted email, but another client can leave such a draft behind. Releasing it without a check let the restricted message reach new recipients.
- Scope: `restricted_distribution_composer_extension.dart`, `draft_answering_composer_extension.dart`. See ADR-0126.

## 2026-12-28, [Product] An answer follows the live restricted distribution status of the account

- Context: a composer opened before the account had the `dr` label ignored the `dr` keyword of the email it answers, so the answer could go out unrestricted once the label appeared.
- Decision: a reply or forward keeps the requirement from the keyword of the answered email, and the live status of the account decides whether it applies.
- Decided by: Dat Vu, in linagora/tmail-flutter#5263, to match the React client.
- Why: reading the status once when the composer opens loses the requirement, and nothing restores it before the email is sent.
- Scope: `restricted_distribution_composer_extension.dart`. See ADR-0126.
