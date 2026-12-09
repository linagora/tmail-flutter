import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';

/// Explicit logout must not leave reload snapshots that reopen after re-login.
class WebComposerSessionPrepare implements SessionPrepareHandler {
  const WebComposerSessionPrepare();

  @override
  String get name => 'webComposers';

  @override
  Set<SessionEndTrigger> get triggers => const {SessionEndTrigger.userSignOut};

  @override
  Future<void> onPrepare(SessionEndContext context) async {
    if (!PlatformInfo.isWeb) return;
    final session = context.session;
    final accountId = context.accountId;
    if (session == null || accountId == null) return;

    // Close composers first so no beforeunload writes a snapshot back.
    getBinding<ComposerManager>()?.removeAllComposers();
    getBinding<TwakeAppManager>()?.setHasComposer(false);

    final interactor = getBinding<RemoveAllComposerCacheInteractor>();
    if (interactor == null) return;

    final result = await interactor.execute(accountId, session.username);
    result.fold(
      (failure) => logWarning(
        'WebComposerSessionPrepare: failure=${failure.runtimeType}',
      ),
      (_) {},
    );
  }
}
