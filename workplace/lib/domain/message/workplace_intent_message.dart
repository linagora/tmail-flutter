import 'dart:convert';

import 'package:core/utils/app_logger.dart';

import '../entity/drive_document.dart';

/// Parses one raw intent message; throws [FormatException] when it is not a
/// JSON object, so a caller can route it to its failure path.
WorkplaceIntentMessage parseWorkplaceIntentMessage(String intentId, String raw) {
  final map = jsonDecode(raw);
  if (map is! Map<String, dynamic>) {
    throw const FormatException('Intent message is not a JSON object');
  }
  final type = map['type'] as String? ?? '';
  return switch (type) {
    _ when type == 'intent-$intentId:ready' => const WorkplaceIntentReadyMessage(),
    _ when type == 'intent-$intentId:readyToUse' => const WorkplaceIntentReadyToUseMessage(),
    _ when type == 'intent-$intentId:hideCross' => const WorkplaceIntentHideCrossMessage(),
    _ when type == 'intent-$intentId:showCross' => const WorkplaceIntentShowCrossMessage(),
    _ when type == 'intent-$intentId:done' => WorkplaceIntentDoneMessage.fromJson(map),
    _ when type == 'intent-$intentId:error' => WorkplaceIntentErrorMessage.fromJson(map['error']),
    _ when type == 'intent-$intentId:cancel' => const WorkplaceIntentCancelMessage(),
    _ => WorkplaceIntentUnknownMessage(type),
  };
}

sealed class WorkplaceIntentMessage {
  const WorkplaceIntentMessage();

  factory WorkplaceIntentMessage.parse(String intentId, String raw) =>
      parseWorkplaceIntentMessage(intentId, raw);
}

final class WorkplaceIntentReadyMessage extends WorkplaceIntentMessage {
  const WorkplaceIntentReadyMessage();
}

final class WorkplaceIntentReadyToUseMessage extends WorkplaceIntentMessage {
  const WorkplaceIntentReadyToUseMessage();
}

/// Drive asks to hide or show the Close button of its page.
sealed class WorkplaceIntentCrossMessage extends WorkplaceIntentMessage {
  final bool hidden;

  const WorkplaceIntentCrossMessage({required this.hidden});
}

final class WorkplaceIntentHideCrossMessage extends WorkplaceIntentCrossMessage {
  const WorkplaceIntentHideCrossMessage() : super(hidden: true);
}

final class WorkplaceIntentShowCrossMessage extends WorkplaceIntentCrossMessage {
  const WorkplaceIntentShowCrossMessage() : super(hidden: false);
}

final class WorkplaceIntentErrorMessage extends WorkplaceIntentMessage {
  final String? message;
  final int? status;

  const WorkplaceIntentErrorMessage({this.message, this.status});

  /// Drive sends either a plain string or `{message, status}`; anything else
  /// is an error with no detail.
  factory WorkplaceIntentErrorMessage.fromJson(Object? error) {
    if (error is String) return WorkplaceIntentErrorMessage(message: error);
    if (error is! Map) return const WorkplaceIntentErrorMessage();
    final status = error['status'];
    final message = error['message'];
    return WorkplaceIntentErrorMessage(
      message: message is String ? message : null,
      status: status is int ? status : int.tryParse('$status'),
    );
  }
}

final class WorkplaceIntentCancelMessage extends WorkplaceIntentMessage {
  const WorkplaceIntentCancelMessage();
}

final class WorkplaceIntentUnknownMessage extends WorkplaceIntentMessage {
  final String type;
  const WorkplaceIntentUnknownMessage(this.type);
}

final class WorkplaceIntentDoneMessage extends WorkplaceIntentMessage {
  /// Picked documents (PICK); empty when the payload is not a list.
  final List<DriveDocument> documents;

  /// The raw payload, parsed by whoever started a non-PICK intent.
  final Object? document;

  const WorkplaceIntentDoneMessage(this.documents, [this.document]);

  factory WorkplaceIntentDoneMessage.fromJson(Map<String, dynamic> json) {
    final document = json['document'];
    final raw = document is List ? document : const [];
    final documents = <DriveDocument>[];
    for (final e in raw) {
      final doc = _tryParseDocument(e);
      if (doc != null) documents.add(doc);
    }
    return WorkplaceIntentDoneMessage(documents, document);
  }

  static DriveDocument? _tryParseDocument(dynamic e) {
    try {
      final doc = DriveDocument.fromJson(e as Map<String, dynamic>);
      if (doc.size < 0) {
        log('driveIntent: skipping doc ${doc.id} with negative size ${doc.size}');
        return null;
      }
      if (_hasUnsafeUrl(doc)) {
        log('driveIntent: skipping doc ${doc.id} with non-http(s) URL scheme');
        return null;
      }
      return doc;
    } catch (err) {
      log('driveIntent: skipping malformed document entry: $err');
      return null;
    }
  }

  static bool _hasUnsafeUrl(DriveDocument doc) {
    for (final uri in [doc.sharingLink, doc.downloadLink]) {
      if (uri == null) continue;
      if (uri.scheme != 'http' && uri.scheme != 'https') return true;
    }
    return false;
  }
}
