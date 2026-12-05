import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';

part 'save_to_drive_results_notifier.g.dart';

/// Save results by email key then blob ID. Cleared when the account changes.
@Riverpod(keepAlive: true)
class SaveToDriveResultsNotifier extends _$SaveToDriveResultsNotifier {
  @override
  Map<String, Map<String, BlobDriveResult>> build() {
    ref.listen<ActiveAccount?>(activeAccountProvider, (previous, next) {
      if (previous?.accountId != next?.accountId) state = const {};
    });
    return const {};
  }

  BlobDriveResult? resultOf(String emailKey, String blobId) =>
      state[emailKey]?[blobId];

  /// Ignored once another account is shown: a late result of the previous
  /// account must not come back after the store was cleared.
  void writeSaved(
    AccountId accountId,
    String emailKey,
    String blobId,
    BlobDriveResult result,
  ) {
    if (ref.read(activeAccountProvider)?.accountId != accountId) return;
    state = {
      ...state,
      emailKey: {...?state[emailKey], blobId: result},
    };
  }
}
