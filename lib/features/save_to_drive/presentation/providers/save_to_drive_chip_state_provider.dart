import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_email_shown_provider.dart';

part 'save_to_drive_chip_state_provider.g.dart';

/// Chip state of one attachment: running work first, then the stored result.
@riverpod
LinagoraAttachmentDriveState saveToDriveChipState(
  Ref ref,
  DriveSaveScopeKey key,
  String emailKey,
  String blobId,
) {
  ref.watch(driveEmailShownProvider(emailKey));
  final activity = ref.watch(driveSaveSessionProvider(key));
  if (activity.containsKey('$emailKey/$blobId')) return LinagoraAttachmentDriveState.saving;
  final results = ref.watch(saveToDriveResultsProvider);
  if (results[emailKey]?.blobs[blobId]?.showsSaved == true) {
    return LinagoraAttachmentDriveState.saved;
  }
  return ref.watch(driveLookupSessionProvider(key)).contains(emailKey)
      ? LinagoraAttachmentDriveState.checking
      : LinagoraAttachmentDriveState.idle;
}
