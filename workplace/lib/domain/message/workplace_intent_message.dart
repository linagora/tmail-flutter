import 'dart:convert';

/// Parses one raw intent message; throws [FormatException] when it is not a
/// JSON object, so a caller can route it to its failure path.
WorkplaceIntentMessage parseWorkplaceIntentMessage(String intentId, String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Intent message is not a JSON object');
  }
  final type = decoded['type'] as String? ?? '';
  return switch (type) {
    _ when type == 'intent-$intentId:ready' => const WorkplaceIntentReadyMessage(),
    _ when type == 'intent-$intentId:readyToUse' => const WorkplaceIntentReadyToUseMessage(),
    _ when type == 'intent-$intentId:done' => WorkplaceIntentDoneMessage(decoded['document']),
    _ when type == 'intent-$intentId:error' => WorkplaceIntentErrorMessage.fromJson(decoded['error']),
    _ when type == 'intent-$intentId:cancel' => const WorkplaceIntentCancelMessage(),
    _ when type == 'intent-$intentId:hideCross' => const WorkplaceIntentHideCrossMessage(),
    _ when type == 'intent-$intentId:showCross' => const WorkplaceIntentShowCrossMessage(),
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

/// Drive's own picker UI asks Mail to hide or show its close control.
final class WorkplaceIntentHideCrossMessage extends WorkplaceIntentMessage {
  const WorkplaceIntentHideCrossMessage();
}

final class WorkplaceIntentShowCrossMessage extends WorkplaceIntentMessage {
  const WorkplaceIntentShowCrossMessage();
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

/// `done`: the raw payload, parsed by whoever started the intent.
final class WorkplaceIntentDoneMessage extends WorkplaceIntentMessage {
  final Object? document;
  const WorkplaceIntentDoneMessage(this.document);
}
