import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/feedback/save_to_drive_feedback.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

part 'drive_save_session_notifier.g.dart';

typedef _SaveEnd = ({DriveUploadOutcome? outcome, SaveToDriveFailureCause? cause});

/// Saves started from one conversation view, one after another in tap order.
/// Leaving the view disposes it: the running upload is cut and nothing shows.
@riverpod
class DriveSaveSession extends _$DriveSaveSession {
  final _stop = DriveIntentCancelSignal();
  Future<void> _tail = Future.value();

  @override
  Map<String, BlobActivity> build(DriveSaveScopeKey key) {
    ref.onDispose(_stop.cancel);
    return const {};
  }

  void saveOne(SaveToDriveTarget target) {
    final blobId = target.attachment.blobId;
    if (blobId == null || state.containsKey(target.blobKey)) return;
    final results = ref.read(saveToDriveResultsProvider.notifier);
    if (results.resultOf(target.emailKey, blobId.value) != null) return;
    state = {...state, target.blobKey: BlobActivity.queued};
    final support = ref.read(saveToDriveSupportProvider.notifier);
    _tail = _tail.then((_) => _run(target, results, support));
  }

  /// Never throws, so one failed save cannot stop the saves queued behind it.
  Future<void> _run(
    SaveToDriveTarget target,
    SaveToDriveResultsNotifier results,
    SaveToDriveSupportNotifier support,
  ) async {
    if (!ref.mounted || _stop.isCancelled) return;
    try {
      state = {...state, target.blobKey: BlobActivity.saving};
      final end = await _save(target);
      final outcome = end.outcome;
      // Results outlive the view: a save that finished while leaving is kept.
      if (outcome is DriveUploadNotSaved &&
          outcome.reason == DriveNotSavedReason.unsupported) {
        support.markUnsupported(WorkplaceAction.upload);
      }
      if (outcome is DriveUploadSaved || outcome is DriveUploadSavedUnreferenced) {
        _writeSaved(results, target, outcome!);
      }
      if (!ref.mounted) return;
      final context = currentOverlayContext;
      if (context != null && context.mounted) {
        showSaveOneFeedback(context, outcome: outcome, cause: end.cause);
      }
    } catch (error, stack) {
      logError('DriveSaveSession::run: failed', exception: error, stackTrace: stack);
    } finally {
      if (ref.mounted) state = {...state}..remove(target.blobKey);
    }
  }

  void _writeSaved(
    SaveToDriveResultsNotifier results,
    SaveToDriveTarget target,
    DriveUploadOutcome outcome,
  ) {
    final now = DateTime.now();
    final result = switch (outcome) {
      DriveUploadSaved(:final file) => BlobSavedResult(file, now),
      DriveUploadSavedUnreferenced(:final file) => BlobSavedUnreferencedResult(file, now),
      _ => null,
    };
    if (result == null) return;
    results.writeSaved(
      target.accountId,
      target.emailKey,
      target.attachment.blobId!.value,
      result,
    );
  }

  Future<_SaveEnd> _save(SaveToDriveTarget target) async {
    try {
      final platformUrl = ref.read(saveToDriveAvailabilityProvider).platformUrl;
      final blobId = target.attachment.blobId;
      if (platformUrl == null || blobId == null) {
        return (outcome: null, cause: SaveToDriveFailureCause.unavailable);
      }
      final url = await _mint(target);
      if (!ref.mounted) return (outcome: null, cause: null);
      if (url == null) return (outcome: null, cause: SaveToDriveFailureCause.blobAccess);

      final request = DriveUploadRequest(
        url: url,
        name: target.attachment.generateFileName(),
        reference: DriveAttachmentReference(
          accountId: target.accountId.id.value,
          emailId: target.emailId.id.value,
          blobId: blobId.value,
        ),
        expectedSize: target.attachment.size?.value.toInt(),
      );
      final client = ref.read(driveIntentClientProvider);
      final outcome = await ref
          .read(workplaceAccessModeRunnerProvider)
          .runSession(
            platformUrl,
            BridgePolicy.noBearerReplay,
            (session) => client.upload(session, platformUrl, request, cancel: _stop),
          );
      return (outcome: outcome, cause: causeOf(outcome));
    } on BlobAccessTimeout {
      return (outcome: null, cause: SaveToDriveFailureCause.unreachable);
    } catch (error, stack) {
      logError('DriveSaveSession::save: failed', exception: error, stackTrace: stack);
      return (outcome: null, cause: SaveToDriveFailureCause.unreachable);
    }
  }

  /// Null when the blob URL could not be minted; a timeout is rethrown.
  Future<Uri?> _mint(SaveToDriveTarget target) async {
    final blobId = target.attachment.blobId!;
    try {
      final granted = await ref
          .read(unauthenticatedBlobAccessApiProvider)
          .mint(target.session, target.accountId, [blobId]);
      final access = granted[blobId];
      return access is BlobAccessGranted ? access.url : null;
    } on BlobAccessTimeout {
      rethrow;
    } catch (error) {
      logError('DriveSaveSession::mint: refused', exception: error);
      return null;
    }
  }
}
