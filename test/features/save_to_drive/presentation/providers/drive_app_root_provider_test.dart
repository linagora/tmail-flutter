import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_app_root_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_repository_provider.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/entity/workplace_request_context.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';

class _WorkplaceRepository extends Fake implements WorkplaceRepository {
  _WorkplaceRepository(this.flat);

  final bool flat;
  bool fail = false;

  @override
  Future<String> exchangeToken(Uri platformUrl, String oidcIdToken) async =>
      'drive-token';

  @override
  Future<bool> hasFlatSubdomains(WorkplaceRequestContext context) async {
    if (fail) throw StateError('Discovery failed');
    return flat;
  }
}

ProviderContainer _container(_WorkplaceRepository repository) =>
    ProviderContainer.test(
      overrides: [
        workplaceRepositoryProvider.overrideWithValue(repository),
        workplaceAccessModeRunnerProvider.overrideWithValue(
          WorkplaceAccessModeRunner(
            exchangeTokenInteractor: ExchangeDriveTokenInteractor(repository),
            oidcTokenGetter: () => 'oidc-token',
            oidcRefreshTrigger: () async => null,
            isBridgeAvailable: () => false,
          ),
        ),
      ],
    );

void main() {
  final platformUrl = Uri.parse('https://user.example.com');

  test('resolves a flat Drive host', () async {
    final container = _container(_WorkplaceRepository(true));

    final root = await container.read(driveAppRootProvider(platformUrl).future);

    expect(root.host, 'user-drive.example.com');
  });

  test('resolves a nested Drive host', () async {
    final container = _container(_WorkplaceRepository(false));

    final root = await container.read(driveAppRootProvider(platformUrl).future);

    expect(root.host, 'drive.user.example.com');
  });

  test('can resolve the root after a discovery failure and invalidation', () async {
    final repository = _WorkplaceRepository(false)..fail = true;
    final container = _container(repository);
    final provider = driveAppRootProvider(platformUrl);

    await expectLater(container.read(provider.future), throwsStateError);

    repository.fail = false;
    container.invalidate(provider);
    final root = await container.read(provider.future);

    expect(root.host, 'drive.user.example.com');
  });
}
