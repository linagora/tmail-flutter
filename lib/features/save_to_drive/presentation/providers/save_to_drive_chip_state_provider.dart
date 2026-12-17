import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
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
  String emailKey,
  String blobId, {
  bool hasKeyword = false,
}) {
  ref.watch(driveEmailShownProvider(emailKey));
  final activity = ref.watch(driveSaveSessionProvider(key))['$emailKey/$blobId'];
  // Only a started upload is Saving; a queued save waits on its pre-save LOOKUP.
  if (activity == BlobActivity.saving) return LinagoraAttachmentDriveState.saving;
  final emailResults = ref.watch(saveToDriveResultsProvider)[emailKey];
  final result = emailResults?.blobs[blobId];
  if (result?.showsSaved == true) return LinagoraAttachmentDriveState.saved;
  final checking = result is BlobNotConfirmedResult ||
      ref.watch(driveLookupSessionProvider(key)).contains(emailKey) ||
      _isLookupDue(ref, key, emailKey, emailResults, hasKeyword);
  if (checking) return LinagoraAttachmentDriveState.checking;
  return activity == null ? LinagoraAttachmentDriveState.idle : LinagoraAttachmentDriveState.saving;
}

/// A LOOKUP the view is about to start on open: Checking shows from the first
/// frame instead of after the post-frame start. Mirrors DriveLookupSession.onOpen.
bool _isLookupDue(
  Ref ref,
  DriveSaveScopeKey key,
  String emailKey,
  EmailDriveResults? emailResults,
  bool hasKeyword,
) {
  if (!ref.watch(saveToDriveAvailabilityProvider).canLookup) return false;
  if (ref.watch(driveLookupAskedProvider(key)).contains(emailKey)) return false;
  final saved = hasKeyword || (emailResults?.blobs.values.any((result) => result.showsSaved) ?? false);
  return saved && !ref.read(saveToDriveResultsProvider.notifier).isLookupFresh(emailKey, DateTime.now());
}
