import 'package:core/presentation/state/failure.dart';
import 'package:core/utils/app_logger.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/handle_urgent_exception.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_url_mint.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_unreachable_error.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_one_end.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/state/mint_blob_url_state.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

/// The run's access mode with the only address its token may be sent to.
typedef DriveRunSession = ({Uri platformUrl, WorkplaceAccessMode accessMode});

/// Mints the blob URL and sends one UPLOAD with the run's access mode. Never throws.
class DriveAttachmentUploader with InteractorConsumer {
  DriveAttachmentUploader(this._ref);

  final Ref _ref;

  Future<SaveOneEnd> upload(
    SaveToDriveTarget target,
    DriveIntentCancelSignal cancel,
    DriveRunSession? run,
  ) async {
    try {
      // Read live: turning Save to Drive off ends the run.
      final available = _ref.read(saveToDriveAvailabilityProvider).platformUrl != null;
      final blobId = target.attachment.blobId;
      if (!available || blobId == null || run == null) {
        return const SaveOneNotStarted(SaveToDriveFailureCause.unavailable);
      }
      final minted = await _mint(target, blobId);
      final url = minted.url;
      if (url == null) return minted.end!;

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
      final outcome = await _ref
          .read(driveIntentClientProvider)
          .upload(run.accessMode, run.platformUrl, request, cancel: cancel);
      final end = SaveOneUploaded(outcome);
      final cause = end.cause;
      if (cause != null) logWarning('DriveSaveSession::save: not saved (${cause.name})');
      return end;
    } catch (error, stack) {
      if (isDriveUnreachableError(error)) {
        logWarning('DriveSaveSession::save: Drive could not be reached: ${error.runtimeType}');
      } else {
        logError('DriveSaveSession::save: failed', exception: error, stackTrace: stack);
      }
      return const SaveOneNotStarted(SaveToDriveFailureCause.unreachable);
    }
  }

  /// The URL, or the end of the save when none could be minted.
  Future<({Uri? url, SaveOneEnd? end})> _mint(SaveToDriveTarget target, Id blobId) async {
    BlobUrlMint? mint;
    Object? failure;
    await consumeInteractor(InteractorConsumeRequest(
      run: () => _ref
          .read(mintBlobUrlInteractorProvider)
          .execute(target.session, target.accountId, blobId)
          .last,
      isStale: () => !_ref.mounted,
      onSuccess: (success) {
        if (success is MintBlobUrlSuccess) mint = success.mint;
      },
      onFailure: (error, _) => failure = error,
    ));
    if (!_ref.mounted) return (url: null, end: const SaveOneSilent());
    if (failure != null) {
      // consumeInteractor logged it, and an urgent error (re-login) already took over.
      return (
        url: null,
        end: isUrgentException(failure) && !_isOffline(failure)
            ? const SaveOneSilent()
            : const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
      );
    }
    return switch (mint) {
      BlobUrlMinted(:final url) => (url: url, end: null),
      BlobUrlRefused(:final reason) => _notMinted(
          'refused (${reason.type})',
          const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
        ),
      BlobUrlNotSupported() => _notMinted(
          'not supported',
          const SaveOneNotStarted(SaveToDriveFailureCause.unavailable, unsupported: true),
        ),
      BlobUrlTimedOut() => _notMinted(
          'timed out',
          const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
        ),
      null => (url: null, end: const SaveOneSilent()),
    };
  }

  /// The shared handling shows nothing for a lost network on mobile.
  bool _isOffline(Object? failure) =>
      failure is FeatureFailure && failure.exception is NoNetworkError;

  ({Uri? url, SaveOneEnd? end}) _notMinted(String why, SaveOneEnd end) {
    logWarning('DriveSaveSession::mint: $why');
    return (url: null, end: end);
  }
}
