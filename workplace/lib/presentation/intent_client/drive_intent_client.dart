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
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const uploadResultTimeout = Duration(seconds: 60);
  static const lookupChunkTimeout = Duration(seconds: 30);
  static const lookupChunkSize = 100;

  final DriveIntentCreator _creator;
  final DriveIntentProtocol _protocol;
  final DriveIntentHostFactory _hostFactory;
  final DateTime Function() _now;

  Future<DriveUploadOutcome> upload(
    WorkplaceAccessSession session,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) async {
    if (cancel?.isCancelled ?? false) {
      return const DriveUploadNotSaved(DriveNotSavedReason.cancelled);
    }
    final config = WorkplaceUploadIntentConfig(request);
    final WorkplaceIntent intent;
    try {
      intent = await _creator.create(session, platformUrl, config);
    } catch (error) {
      return DriveUploadNotSaved(_creationReason(error), error: error);
    }
    final createdAt = _now();
    DateTime? dispatchedAt;
    final result = await _protocol.run(DriveIntentRunRequest(
      intent: intent,
      data: WorkplaceIntentDataBuilder.dataOf(config),
      host: _hostFactory(),
      resultTimeout: uploadResultTimeout,
      cancel: cancel ?? DriveIntentCancelSignal(),
      onDispatched: (at) => dispatchedAt = at,
    ));
    return _uploadOutcome(result, request, dispatchedAt ?? createdAt);
  }

  DriveNotSavedReason _creationReason(Object error) => switch (error) {
        WorkplaceIntentUnsupportedException() => DriveNotSavedReason.unsupported,
        WorkplaceIntentForbiddenException() => DriveNotSavedReason.forbidden,
        _ => DriveNotSavedReason.unreachable,
      };

  DriveUploadOutcome _uploadOutcome(
    DriveIntentResult result,
    DriveUploadRequest request,
    DateTime dispatchedAt,
  ) {
    DriveUploadUnconfirmed unconfirmed(DriveUnconfirmedReason reason) =>
        DriveUploadUnconfirmed(reason, dispatchedAt: dispatchedAt);
    return switch (result) {
      DriveIntentDone(:final document) => classifyUploadDone(document, request, dispatchedAt),
      DriveIntentErrored(:final message, :final status) => DriveUploadNotSaved(
          status == 413 ? DriveNotSavedReason.quotaExceeded : DriveNotSavedReason.uploadError,
          error: DriveIntentErrorException(message: message, status: status),
        ),
      DriveIntentCancelledByDrive() => const DriveUploadNotSaved(DriveNotSavedReason.cancelled),
      DriveIntentPageFailed(:final error) => DriveUploadNotSaved(DriveNotSavedReason.unreachable, error: error),
      DriveIntentTimedOut(dispatched: false) ||
      DriveIntentRendererGone(dispatched: false) => const DriveUploadNotSaved(DriveNotSavedReason.unreachable),
      DriveIntentAborted(dispatched: false) => const DriveUploadNotSaved(DriveNotSavedReason.cancelled),
      DriveIntentTimedOut() || DriveIntentAborted() => unconfirmed(DriveUnconfirmedReason.timeout),
      DriveIntentRendererGone() => unconfirmed(DriveUnconfirmedReason.rendererGone),
    };
  }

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
      final ids = chunk.map((reference) => reference.id).toList();
      if (cancel?.isCancelled ?? false) {
        unanswered.addAll(ids);
        continue;
      }
      final Map<String, String?>? answer;
      try {
        answer = await _lookupChunk(session, platformUrl, chunk, cancel);
      } on WorkplaceIntentUnsupportedException {
        return const DriveLookupUnsupported();
      }
      for (final id in ids) {
        if (answer != null && answer.containsKey(id)) {
          fileIdByRefId[id] = answer[id];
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
