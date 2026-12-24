import 'package:core/utils/app_logger.dart';
import 'package:flutter/widgets.dart';

import '../../data/model/workplace_intent_data_builder.dart';
import '../../domain/entity/drive_attachment_reference.dart';
import '../../domain/entity/drive_lookup_answer.dart';
import '../../domain/entity/drive_move_outcome.dart';
import '../../domain/entity/drive_upload_outcome.dart';
import '../../domain/entity/drive_upload_request.dart';
import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/entity/workplace_intent.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import 'drive_intent_cancel_signal.dart';
import 'drive_intent_creator.dart';
import 'drive_intent_host.dart';
import 'drive_intent_protocol.dart';
import 'drive_intent_result.dart';
import 'drive_lookup_parser.dart';
import 'drive_move_launcher.dart';
import 'drive_upload_classifier.dart';

typedef DriveIntentHostFactory = DriveIntentHost Function();

/// Runs hidden Drive intents and opens a visible folder picker for MOVE.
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

  Future<DriveMoveOutcome> move(
    BuildContext context,
    WorkplaceAccessMode accessMode,
    Uri platformUrl,
    WorkplaceMoveIntentConfig config,
  ) => launchDriveMove(
    context,
    intentLoader: () => _creator.create(accessMode, platformUrl, config),
    config: config,
  );

  Future<DriveUploadOutcome> upload(
    WorkplaceAccessMode accessMode,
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
      intent = await _creator.create(accessMode, platformUrl, config);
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
      DriveIntentErrored(:final message, :final status, :final sentAt) => DriveUploadNotSaved(
          status == 413 ? DriveNotSavedReason.quotaExceeded : DriveNotSavedReason.uploadError,
          error: DriveIntentErrorException(message: message, status: status),
          dispatchedAt: sentAt,
        ),
      DriveIntentCancelledByDrive(:final sentAt) =>
        DriveUploadNotSaved(DriveNotSavedReason.cancelled, dispatchedAt: sentAt),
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

  /// Asks Drive which [references] already have a saved file.
  Future<DriveLookupAnswer> lookup(
    WorkplaceAccessMode accessMode,
    Uri platformUrl,
    List<DriveAttachmentReference> references, {
    DriveIntentCancelSignal? cancel,
  }) async {
    if (references.isEmpty) return const DriveLookupAnswered({}, {});
    if (references.any((reference) => !reference.isValid)) {
      return DriveLookupAnswered(const {}, {
        for (final reference in references) reference.id: DriveLookupGap.rejected,
      });
    }
    final unique = {for (final reference in references) reference.id: reference}.values.toList();
    final fileIdByRefId = <String, String?>{};
    final unanswered = <String, DriveLookupGap>{};
    try {
      for (var start = 0; start < unique.length; start += lookupChunkSize) {
        final chunk = unique.skip(start).take(lookupChunkSize).toList();
        final (files, gap) = await _lookupChunk(accessMode, platformUrl, chunk, cancel);
        _collectChunk(chunk, files, gap, fileIdByRefId, unanswered);
      }
    } on WorkplaceIntentUnsupportedException {
      return const DriveLookupUnsupported();
    }
    return DriveLookupAnswered(fileIdByRefId, unanswered);
  }

  void _collectChunk(
    List<DriveAttachmentReference> chunk,
    Map<String, String?> files,
    DriveLookupGap gap,
    Map<String, String?> fileIdByRefId,
    Map<String, DriveLookupGap> unanswered,
  ) {
    for (final reference in chunk) {
      final id = reference.id;
      if (files.containsKey(id)) {
        fileIdByRefId[id] = files[id];
      } else {
        unanswered[id] = gap;
      }
    }
  }

  Future<(Map<String, String?>, DriveLookupGap)> _lookupChunk(
    WorkplaceAccessMode accessMode,
    Uri platformUrl,
    List<DriveAttachmentReference> chunk,
    DriveIntentCancelSignal? cancel,
  ) async {
    const noFiles = <String, String?>{};
    if (cancel?.isCancelled ?? false) return const (noFiles, DriveLookupGap.stopped);
    final config = WorkplaceLookupIntentConfig(chunk);
    final WorkplaceIntent intent;
    try {
      intent = await _creator.create(accessMode, platformUrl, config);
    } on WorkplaceIntentUnsupportedException {
      rethrow;
    } catch (error, stack) {
      // An Error is a bug: Sentry needs its first throw site, not the rethrow site.
      if (error is Error) {
        logError('DriveIntentClient::lookup: intent not created', exception: error, stackTrace: error.stackTrace ?? stack);
      } else {
        logWarning('DriveIntentClient::lookup: intent not created: ${error.runtimeType}');
      }
      return const (noFiles, DriveLookupGap.failed);
    }
    final result = await _protocol.run(DriveIntentRunRequest(
      intent: intent,
      data: WorkplaceIntentDataBuilder.dataOf(config),
      host: _hostFactory(),
      resultTimeout: lookupChunkTimeout,
      cancel: cancel ?? DriveIntentCancelSignal(),
    ));
    return switch (result) {
      DriveIntentDone(:final document) => (_lookupFiles(document), DriveLookupGap.failed),
      DriveIntentUnsent(:final cut) || DriveIntentUnanswered(:final cut) => (noFiles, _lookupGap(cut)),
      DriveIntentErrored() || DriveIntentPageFailed() || DriveIntentCancelledByDrive() =>
        const (noFiles, DriveLookupGap.failed),
    };
  }

  Map<String, String?> _lookupFiles(Object? document) {
    try {
      return parseLookupFiles(document);
    } on FormatException {
      logWarning('DriveIntentClient::lookup: malformed answer');
      return const {};
    }
  }

  DriveLookupGap _lookupGap(DriveIntentCut cut) => switch (cut) {
        DriveIntentCut.timeout => DriveLookupGap.timeout,
        DriveIntentCut.rendererGone || DriveIntentCut.pageFailed => DriveLookupGap.failed,
        DriveIntentCut.stopped => DriveLookupGap.stopped,
      };
}
