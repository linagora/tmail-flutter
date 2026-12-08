import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_oidc_token.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_repository_provider.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';

part 'workplace_access_mode_runner_provider.g.dart';

@Riverpod(keepAlive: true)
WorkplaceAccessModeRunner workplaceAccessModeRunner(Ref ref) =>
    WorkplaceAccessModeRunner(
      exchangeTokenInteractor: ExchangeDriveTokenInteractor(
        ref.watch(workplaceRepositoryProvider),
      ),
      oidcTokenGetter: currentWorkplaceOidcToken,
      oidcRefreshTrigger: refreshWorkplaceOidcToken,
    );
