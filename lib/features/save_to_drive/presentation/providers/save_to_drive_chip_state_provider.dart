import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_chip_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_drive_results.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_email_shown_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';

part 'save_to_drive_chip_state_provider.g.dart';

/// Chip state of one attachment: running work first, then the stored result.
@riverpod
LinagoraAttachmentDriveState saveToDriveChipState(
  Ref ref,
  DriveSaveScopeKey key,
  DriveChipKey chip,
) {
  final emailKey = chip.emailKey;
  final blobId = chip.blobId;
  ref.watch(driveEmailShownProvider(emailKey));
  final activities = ref.watch(driveSaveSessionProvider(key));
  final activity = activities['$emailKey/$blobId'];
  // Only a started upload is Saving; a queued save waits on its pre-save LOOKUP.
  if (activity == BlobActivity.saving) return LinagoraAttachmentDriveState.saving;
  final emailResults = ref.watch(saveToDriveResultsProvider)[emailKey];
  final result = emailResults?.blobs[blobId];
  if (result?.showsSaved == true) return LinagoraAttachmentDriveState.saved;
  final checkingKeys = ref.watch(driveLookupSessionProvider(key));
  final checking = result is BlobNotConfirmedResult ||
      checkingKeys.contains(emailKey) ||
      checkingKeys.contains('$emailKey/$blobId') ||
      // A queued file waits only on a LOOKUP run for a file of its email in this save queue.
      (activity == BlobActivity.queued &&
          checkingKeys.any((checkKey) => checkKey.startsWith('$emailKey/') && activities.containsKey(checkKey))) ||
      (!ref.watch(driveLookupAskedProvider(key)).contains(emailKey) &&
          isLookupDueOnOpen(
            hasKeyword: chip.hasKeyword,
            stored: emailResults,
            canLookup: ref.watch(saveToDriveAvailabilityProvider).canLookup,
            now: DateTime.now(),
          ));
  if (checking) return LinagoraAttachmentDriveState.checking;
  return activity == null ? LinagoraAttachmentDriveState.idle : LinagoraAttachmentDriveState.saving;
}
