import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  late ProviderContainer container;
  late SaveToDriveResultsNotifier results;

  final saved = BlobSavedResult(
    const DriveStoredFile(fileId: 'file-1'),
    DateTime.utc(2026, 12, 4),
  );
  final unreferenced = BlobSavedUnreferencedResult(
    const DriveStoredFile(fileId: 'file-2'),
    DateTime.utc(2026, 12, 4),
  );

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    results = container.read(saveToDriveResultsProvider.notifier);
  });

  final alice = DelegationFixtures.aliceAccountId;

  test('writeSaved stores results by email and blob ID', () {
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    expect(results.resultOf('account:email-1', 'blob-1'), isNull);

    results.writeSaved(alice, 'account:email-1', 'blob-1', saved);
    results.writeSaved(alice, 'account:email-1', 'blob-2', unreferenced);
    results.writeSaved(alice, 'account:email-2', 'blob-1', unreferenced);

    expect(results.resultOf('account:email-1', 'blob-1'), same(saved));
    expect(results.resultOf('account:email-1', 'blob-2'), same(unreferenced));
    expect(results.resultOf('account:email-2', 'blob-1'), same(unreferenced));
    expect(results.resultOf('account:email-2', 'blob-2'), isNull);
  });

  test('clears saved results when the active account changes', () {
    final activeAccount = container.read(activeAccountProvider.notifier);
    activeAccount.applySession(DelegationFixtures.session());
    final emailKey = '${DelegationFixtures.aliceAccountId.id.value}:email-1';
    results.writeSaved(alice, emailKey, 'blob-1', saved);

    activeAccount.applySession(DelegationFixtures.session(state: 'state-2'));
    expect(results.resultOf(emailKey, 'blob-1'), same(saved));
    expect(activeAccount.select(DelegationFixtures.bobAccountId), isTrue);

    expect(results.resultOf(emailKey, 'blob-1'), isNull);
    expect(container.read(saveToDriveResultsProvider), isEmpty);
  });

  test('ignores a late result of an account that is no longer shown', () {
    final activeAccount = container.read(activeAccountProvider.notifier);
    activeAccount.applySession(DelegationFixtures.session());
    expect(activeAccount.select(DelegationFixtures.bobAccountId), isTrue);

    results.writeSaved(alice, 'account:email-1', 'blob-1', saved);

    expect(container.read(saveToDriveResultsProvider), isEmpty);
  });
}
