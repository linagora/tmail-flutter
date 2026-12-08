import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/utils/keyboard_utils.dart';
import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/widgets.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:rich_text_composer/rich_text_composer.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/create_email_request.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_auto_save_notifier.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_cache_interactor_providers.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/state/save_composer_cache_state.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

typedef MobileSnapshotRestore = ({HtmlEditorApi api, String html, AccountId accountId, UserName userName});

typedef ClearComposerSnapshot = Future<void> Function();

extension HandleMobileAutoSaveExtension on ComposerController {
  static const _periodicSnapshotInterval = Duration(seconds: 30);
  static const _getContentTimeout = Duration(seconds: 2);
  // Filters transient inactive events (overlays, incoming calls) that resolve quickly.
  static const _inactiveGuardDelay = Duration(milliseconds: 300);
  // A save stuck on the network must not hold the close, and the ended-account sweep removes what it writes later.
  static const _pendingSaveWait = Duration(seconds: 5);
  static const _backgroundStates = {AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused};

  void initMobileAutoSave() {
    if (autoSaveComposerId == null) return;
    mobileAutoSaveLifecycleListener ??= AppLifecycleListener(
      onStateChange: _onLifecycleStateChanged,
    );
    _startPeriodicContentSnapshot();
    log('HandleMobileAutoSaveExtension::initMobileAutoSave: initialized');
  }

  void disposeMobileAutoSave() {
    inactiveGuardTimer?.cancel();
    inactiveGuardTimer = null;
    periodicSnapshotTimer?.cancel();
    periodicSnapshotTimer = null;
    mobileAutoSaveLifecycleListener?.dispose();
    mobileAutoSaveLifecycleListener = null;
  }

  // Android-only: provider is guarded against memory leaks on other platforms.
  // Called before navigation while still in foreground (no Hive write race).
  Future<void> markCleanClose() async {
    if (!PlatformInfo.isAndroid) return;
    final notifier = _autoSaveNotifier();
    if (notifier == null) return;
    notifier.setCleanClose();
    await _persistCleanCloseToCache();
    log('HandleMobileAutoSaveExtension::markCleanClose: flagged and persisted');
  }

  Future<void> _persistCleanCloseToCache() async {
    final accountId = composerAccountId;
    final userName = mailboxDashBoardController.sessionCurrent?.username;
    if (accountId == null || userName == null) return;
    try {
      await appProviderContainer
          .read(markComposerLocalCacheCleanCloseProvider)
          .execute(accountId, userName)
          .timeout(const Duration(seconds: 2));
    } catch (e) {
      logWarning('HandleMobileAutoSaveExtension::_persistCleanCloseToCache: write failed or timed out – $e');
    }
  }

  ComposerAutoSaveNotifier? _autoSaveNotifier() {
    final id = autoSaveComposerId;
    if (id == null) return null;
    return appProviderContainer.read(composerAutoSaveProvider(id).notifier);
  }

  Future<String?> _fetchEditorContent() async {
    try {
      return await htmlEditorApi?.getText().timeout(_getContentTimeout);
    } catch (e) {
      log('HandleMobileAutoSaveExtension::_fetchEditorContent: error=$e');
      return null;
    }
  }

  void _startPeriodicContentSnapshot() {
    periodicSnapshotTimer?.cancel();
    periodicSnapshotTimer = Timer.periodic(_periodicSnapshotInterval, (_) {
      unawaited(_periodicSaveTask());
    });
  }

  Future<void> _periodicSaveTask() async {
    final content = await _fetchEditorContent();
    if (content != null) _autoSaveNotifier()?.updateLastKnownContent(content);
  }

  void _onLifecycleStateChanged(AppLifecycleState state) {
    log('HandleMobileAutoSaveExtension::_onLifecycleStateChanged: state=$state');
    switch (state) {
      case AppLifecycleState.inactive:
        inactiveGuardTimer?.cancel();
        inactiveGuardTimer = Timer(_inactiveGuardDelay, _startSnapshotSave);
        break;
      case AppLifecycleState.resumed:
        inactiveGuardTimer?.cancel();
        inactiveGuardTimer = null;
        unawaited(restoreIfEditorBlank());
        break;
      default:
        break;
    }
  }

  // Saves can overlap, and the close must wait for every one still running.
  void _startSnapshotSave() {
    final save = _saveSnapshotToCache();
    final earlier = mobileSnapshotSave;
    mobileSnapshotSave = earlier == null ? save : Future.wait([earlier, save]);
    unawaited(save);
  }

  Future<void> restoreIfEditorBlank() async {
    if (_autoSaveNotifier()?.isCleanClose == true) return;
    if (isRestoringFromCache) return;
    isRestoringFromCache = true;
    var restoreFailed = false;
    MobileSnapshotRestore? payload;
    try {
      payload = await _resolveRestorePayload();
      if (payload == null) return;
      // Re-check: user may have closed (isClosed) or navigated away (isCleanClose)
      // during the async resolution above.
      if (isClosed || _autoSaveNotifier()?.isCleanClose == true) return;
      await _applyRestoredPayload(payload);
      // The shown account may change during setText, so the snapshot read is the one cleared.
      await _clearSnapshotOf(payload.accountId, payload.userName);
      unrestoredMobileSnapshotOwner = null;
    } catch (e) {
      // The snapshot stays in the cache, and a save now would overwrite it with the blank editor.
      restoreFailed = true;
      unrestoredMobileSnapshotOwner = payload != null
          ? (accountId: payload.accountId, userName: payload.userName)
          : _composerSnapshotOwner();
      logError(
        'HandleMobileAutoSaveExtension::restoreIfEditorBlank: error=${e.runtimeType}',
      );
    } finally {
      isRestoringFromCache = false;
      if (!restoreFailed) _saveSkippedWhileRestoring();
    }
  }

  // A save asked for while restoring was skipped, so a composer sent to the background keeps a snapshot.
  // A pending inactive guard still saves on its own, and still filters a transient inactive event.
  void _saveSkippedWhileRestoring() {
    if (isClosed || inactiveGuardTimer?.isActive == true) return;
    if (_backgroundStates.contains(WidgetsBinding.instance.lifecycleState)) _startSnapshotSave();
  }

  Future<void> _applyRestoredPayload(MobileSnapshotRestore payload) async {
    log('HandleMobileAutoSaveExtension::_applyRestoredPayload: restoring from cache');
    await payload.api.setText(payload.html);
    if (payload.html.isNotEmpty) _autoSaveNotifier()?.updateLastKnownContent(payload.html);
  }

  MobileSnapshotOwner? _composerSnapshotOwner() {
    final accountId = composerAccountId;
    final userName = mailboxDashBoardController.sessionCurrent?.username;
    if (accountId == null || userName == null) return null;
    return (accountId: accountId, userName: userName);
  }

  Future<MobileSnapshotRestore?> _resolveRestorePayload() async {
    final currentContent = await _fetchEditorContent();
    if (currentContent != null && currentContent.trim().isNotEmpty) return null;

    final owner = _composerSnapshotOwner();
    if (owner == null) return null;
    final (:accountId, :userName) = owner;

    final cache = await _autoSaveNotifier()?.restore(accountId, userName);
    if (cache == null) return null;

    final api = htmlEditorApi;
    if (api == null) return null;

    return (
      api: api,
      html: cache.email?.emailContentList.asHtmlString ?? '',
      accountId: accountId,
      userName: userName,
    );
  }

  // Fresh editor content takes priority; falls back to last known (ADR-0086 Layer 1).
  String _resolveAndSyncContent(
    String? freshContent,
    ComposerAutoSaveNotifier notifier,
  ) {
    if (freshContent != null) {
      if (notifier.mounted) notifier.updateLastKnownContent(freshContent);
      return freshContent;
    }
    return notifier.lastKnownHtmlContent;
  }

  Future<void> _executeCacheSave(
    CreateEmailRequest createEmailRequest,
    ComposerAutoSaveNotifier notifier,
  ) async {
    final saveResult = await saveComposerCacheInteractor.execute(
      createEmailRequest: createEmailRequest,
      isPersistent: true,
      // A composer closed or discarded during the inline image upload must not write its snapshot back.
      isWriteAllowed: () => notifier.mounted && !notifier.isCleanClose,
    );
    saveResult.fold(
      (failure) => logError(
        'HandleMobileAutoSaveExtension::_saveSnapshotToCache: save failure=${failure.runtimeType}',
        exception: failure is FeatureFailure ? failure.exception : null,
      ),
      (success) {
        if (success is! SaveComposerCacheSuccess) return;
        _clearUnrestoredOwnerReplacedBy(createEmailRequest);
        if (notifier.mounted) notifier.onSnapshotSaved();
      },
    );
  }

  // The saved snapshot replaced the one a restore failed to apply, so a blank editor may now be saved over it.
  void _clearUnrestoredOwnerReplacedBy(CreateEmailRequest createEmailRequest) {
    final savedOwner = (accountId: createEmailRequest.accountId, userName: createEmailRequest.session.username);
    if (unrestoredMobileSnapshotOwner == savedOwner) unrestoredMobileSnapshotOwner = null;
  }

  Future<void> _saveSnapshotToCache() async {
    final notifier = _autoSaveNotifier();
    if (notifier == null || notifier.isCleanClose) return;
    // Don't overwrite a valid snapshot while restore is reading and applying it.
    // A kill in this window would leave the cache with empty content.
    if (isRestoringFromCache) return;

    try {
      final freshContent = await _fetchEditorContent();
      final effectiveContent = _resolveAndSyncContent(freshContent, notifier);
      // The next resume retries the restore, so a blank editor must not replace the snapshot first.
      if (unrestoredMobileSnapshotOwner != null && effectiveContent.trim().isEmpty) return;

      KeyboardUtils.hideSystemKeyboardMobile();

      final createEmailRequest = await buildCreateEmailRequestForAutoSave(
        htmlContent: effectiveContent,
      );

      if (createEmailRequest == null) {
        log('HandleMobileAutoSaveExtension::_saveSnapshotToCache: no request, skip');
        return;
      }
      // Re-check: markCleanClose() may have raced during the async gaps above.
      if (notifier.isCleanClose) return;
      await _executeCacheSave(createEmailRequest, notifier);
    } catch (e) {
      logError(
        'HandleMobileAutoSaveExtension::_saveSnapshotToCache: error=${e.runtimeType}',
      );
    }
  }

  void tearDownMobileAutoSave() {
    try {
      disposeMobileAutoSave();
    } finally {
      final id = autoSaveComposerId;
      if (id != null) appProviderContainer.invalidate(composerAutoSaveProvider(id));
    }
  }

  /// A save still uploading inline images skips its write. One already past that check writes, so it is awaited first.
  Future<void> discardComposerMobileSnapshot() async {
    final clearSnapshot = composerMobileSnapshotClearer();
    stopComposerMobileAutoSave();
    await mobileSnapshotSave?.then<void>((_) {}).timeout(_pendingSaveWait, onTimeout: () {});
    await clearSnapshot();
  }

  /// Closing the composer then writes no new snapshot, and the one already stored stays.
  void stopComposerMobileAutoSave() {
    inactiveGuardTimer?.cancel();
    inactiveGuardTimer = null;
    _autoSaveNotifier()?.setCleanClose();
  }

  /// Bound to the account shown now, so it still clears the right snapshot once this composer is gone.
  ClearComposerSnapshot composerMobileSnapshotClearer() {
    final accountId = composerAccountId;
    final userName = mailboxDashBoardController.sessionCurrent?.username;
    final notifier = _autoSaveNotifier();
    if (accountId == null || userName == null || notifier == null) return () async {};
    return () => notifier.clearCache(accountId, userName);
  }

  Future<void> _clearSnapshotOf(AccountId accountId, UserName userName) =>
      _autoSaveNotifier()?.clearCache(accountId, userName) ?? Future.value();
}
