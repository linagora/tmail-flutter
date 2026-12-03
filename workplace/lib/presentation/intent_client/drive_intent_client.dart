import '../../data/model/workplace_intent_data_builder.dart';
import '../../data/transport/workplace_access_session.dart';
import '../../domain/entity/drive_attachment_reference.dart';
import '../../domain/entity/drive_lookup_answer.dart';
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
import 'drive_lookup_parser.dart';
import 'drive_upload_classifier.dart';

typedef DriveIntentHostFactory = DriveIntentHost Function();

/// Runs UPLOAD and LOOKUP against Drive in a hidden page, one new host per
/// intent so a dead renderer never poisons the next call.
class DriveIntentClient {
  DriveIntentClient({
    required this._creator,
    required this._protocol,
    required this._hostFactory,
  });

  static const uploadResultTimeout = Duration(seconds: 60);
  static const lookupChunkTimeout = Duration(seconds: 30);
  static const lookupChunkSize = 100;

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
      };

  /// Asks Drive which [references] already have a saved file, 100 per intent.
  /// A reference missing from the answer is unknown, never "not saved".
  Future<DriveLookupAnswer> lookup(
    WorkplaceAccessSession session,
    Uri platformUrl,
    List<DriveAttachmentReference> references, {
    DriveIntentCancelSignal? cancel,
  }) async {
    assert(references.every((reference) => reference.isValid));
    final unique = {for (final reference in references) reference.id: reference}.values.toList();
    final fileIdByRefId = <String, String?>{};
    final unanswered = <String>{};
    for (var start = 0; start < unique.length; start += lookupChunkSize) {
      final chunk = unique.skip(start).take(lookupChunkSize).toList();
      final Map<String, String?>? answer;
      try {
        answer = await _lookupChunk(session, platformUrl, chunk, cancel);
      } on WorkplaceIntentUnsupportedException {
        return const DriveLookupUnsupported();
      }
      final answered = answer ?? const <String, String?>{};
      for (final reference in chunk) {
        final id = reference.id;
        if (answered.containsKey(id)) {
          fileIdByRefId[id] = answered[id];
        } else {
          unanswered.add(id);
        }
      }
    }
    return DriveLookupAnswered(fileIdByRefId, unanswered);
  }

  /// The chunk's answer, or null when it could not be had. Only
  /// [WorkplaceIntentUnsupportedException] escapes.
  Future<Map<String, String?>?> _lookupChunk(
    WorkplaceAccessSession session,
    Uri platformUrl,
    List<DriveAttachmentReference> chunk,
    DriveIntentCancelSignal? cancel,
  ) async {
    if (cancel?.isCancelled ?? false) return null;
    final config = WorkplaceLookupIntentConfig(chunk);
    final WorkplaceIntent intent;
    try {
      intent = await _creator.create(session, platformUrl, config);
    } on WorkplaceIntentUnsupportedException {
      rethrow;
    } catch (_) {
      return null;
    }
    final result = await _protocol.run(DriveIntentRunRequest(
      intent: intent,
      data: WorkplaceIntentDataBuilder.dataOf(config),
      host: _hostFactory(),
      resultTimeout: lookupChunkTimeout,
      cancel: cancel ?? DriveIntentCancelSignal(),
    ));
    if (result is! DriveIntentDone) return null;
    try {
      return parseLookupFiles(result.document);
    } on FormatException {
      return null;
    }
  }
}
