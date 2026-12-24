import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

class _CountingExchangeRepository extends Fake implements WorkplaceRepository {
  int exchanges = 0;

  @override
  Future<String> exchangeToken(Uri platformUrl, String oidcIdToken) async =>
      'drive-token-${++exchanges}';
}

/// The save queue on the real runner: one Drive token for the session (ADR-0125).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final first = makeSaveTarget(account, 'a');
  final second = makeSaveTarget(account, 'b', emailId: 'email-2');
  final afterSessionEnd = makeSaveTarget(account, 'c');

  test('the queues of a session share one Drive token until it is cleared', () async {
    final repository = _CountingExchangeRepository();
    final runner = WorkplaceAccessModeRunner(
      exchangeTokenInteractor: ExchangeDriveTokenInteractor(repository),
      oidcTokenGetter: () => 'oidc-token',
      oidcRefreshTrigger: () async => null,
      isBridgeAvailable: () => false,
    );
    final client = FakeDriveIntentClient();
    final container = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(runner),
      blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
      saveToDriveAvailabilityProvider.overrideWithValue(
        SaveToDriveAvailability(
          account: account,
          platformUrl: Uri.https('drive.example.com'),
          unsupported: const {},
        ),
      ),
    ]);
    container.read(activeAccountProvider.notifier).applySession(account.session);
    container.listen(driveSaveSessionProvider(key), (_, _) {});
    container.listen(driveLookupSessionProvider(key), (_, _) {});
    final results = container.read(saveToDriveResultsProvider.notifier);
    final lookups = container.read(driveLookupSessionProvider(key).notifier);
    void open(SaveToDriveTarget target) {
      results.show(target.emailKey);
      lookups.register(DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: target.emailId,
        blobIds: [target.attachment.blobId!],
      ));
    }

    for (final target in [first, second, afterSessionEnd]) {
      client.outcomes[target.attachment.blobId!.value] =
          Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'file')));
      client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {})));
    }
    final session = container.read(driveSaveSessionProvider(key).notifier);

    open(first);
    open(second);
    session.save([first, second]);
    await pumpEventQueue();
    expect(client.lookedUp, hasLength(2));
    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(repository.exchanges, 1);

    runner.clearDriveToken();
    open(afterSessionEnd);
    session.saveOne(afterSessionEnd);
    await pumpEventQueue();
    expect(client.uploadedBlobIds, ['a', 'b', 'c']);
    expect(repository.exchanges, 2);
  });
}
