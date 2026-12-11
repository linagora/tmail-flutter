import '../../data/model/workplace_intent_data_builder.dart';
import '../../data/transport/workplace_access_session.dart';
import '../../domain/entity/drive_upload_outcome.dart';
import '../../domain/entity/drive_upload_request.dart';
import '../../domain/entity/workplace_intent.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import 'drive_intent_cancel_signal.dart';
import 'drive_intent_creator.dart';
import 'drive_intent_host.dart';
import 'drive_intent_protocol.dart';
import 'drive_intent_result.dart';
import 'drive_upload_classifier.dart';

typedef DriveIntentHostFactory = DriveIntentHost Function();

/// Runs UPLOAD against Drive in a hidden page, one new host per
/// intent so a dead renderer never poisons the next call.
class DriveIntentClient {
  DriveIntentClient({
    required this._creator,
    required this._protocol,
    required this._hostFactory,
  });

  static const uploadResultTimeout = Duration(seconds: 60);

  final DriveIntentCreator _creator;
  final DriveIntentProtocol _protocol;
  final DriveIntentHostFactory _hostFactory;

  Future<DriveUploadOutcome> upload(
    WorkplaceAccessSession session,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) async {
    if (cancel?.isCancelled ?? false) {
      return const DriveUploadNotSaved(DriveNotSavedReason.stopped);
    }
    // ADR-0118: an invalid reference is a save failure, never sent to Drive.
    if (!request.reference.isValid) {
      return const DriveUploadNotSaved(DriveNotSavedReason.uploadError);
    }
    final config = WorkplaceUploadIntentConfig(request);
    final WorkplaceIntent intent;
    try {
      intent = await _creator.create(session, platformUrl, config);
    } catch (error) {
      return DriveUploadNotSaved(_creationReason(error), error: error);
    }
    final result = await _protocol.run(DriveIntentRunRequest(
      intent: intent,
      data: WorkplaceIntentDataBuilder.dataOf(config),
      host: _hostFactory(),
      resultTimeout: uploadResultTimeout,
      cancel: cancel ?? DriveIntentCancelSignal(),
    ));
    return _uploadOutcome(result, request);
  }

  DriveNotSavedReason _creationReason(Object error) => switch (error) {
        WorkplaceIntentUnsupportedException() => DriveNotSavedReason.unsupported,
        WorkplaceIntentForbiddenException() => DriveNotSavedReason.forbidden,
        _ => DriveNotSavedReason.unreachable,
      };

  DriveUploadOutcome _uploadOutcome(
    DriveIntentResult result,
    DriveUploadRequest request,
  ) => switch (result) {
      DriveIntentDone(:final document, :final sentAt) => classifyUploadDone(document, request, sentAt),
      DriveIntentErrored(:final message, :final status) => DriveUploadNotSaved(
          status == 413 ? DriveNotSavedReason.quotaExceeded : DriveNotSavedReason.uploadError,
          error: DriveIntentErrorException(message: message, status: status),
        ),
      DriveIntentCancelledByDrive() => const DriveUploadNotSaved(DriveNotSavedReason.cancelled),
      DriveIntentPageFailed(:final error) => DriveUploadNotSaved(DriveNotSavedReason.unreachable, error: error),
      DriveIntentUnsent(cut: DriveIntentCut.stopped) => const DriveUploadNotSaved(DriveNotSavedReason.stopped),
      DriveIntentUnsent() => const DriveUploadNotSaved(DriveNotSavedReason.unreachable),
      DriveIntentUnanswered(:final cut, :final sentAt) =>
        DriveUploadUnconfirmed(_unconfirmedReason(cut), dispatchedAt: sentAt),
    };

  DriveUnconfirmedReason _unconfirmedReason(DriveIntentCut cut) => switch (cut) {
        DriveIntentCut.timeout => DriveUnconfirmedReason.timeout,
        DriveIntentCut.rendererGone => DriveUnconfirmedReason.rendererGone,
        DriveIntentCut.stopped => DriveUnconfirmedReason.stopped,
        // The data was posted, so the page failing says nothing about Drive's work.
        DriveIntentCut.pageFailed => DriveUnconfirmedReason.unverifiable,
      };
}
