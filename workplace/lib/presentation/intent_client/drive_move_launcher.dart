import 'package:flutter/material.dart';

import '../../data/model/workplace_intent_data_builder.dart';
import '../../domain/entity/drive_move_outcome.dart';
import '../../domain/entity/drive_stored_file.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../mixin/drive_intent_message_handler_mixin.dart';
import '../model/drive_intent_image_assets.dart';
import '../model/drive_intent_modal_dismiss.dart';
import '../model/drive_intent_outcome.dart';
import '../view/drive_intent_web_view_modal.dart';
import 'drive_stored_file_parser.dart';

/// Shows Drive's folder picker for files already in Drive: a visible modal,
/// since MOVE has its own UI and no deadline.
Future<DriveMoveOutcome> launchDriveMove(
  BuildContext context, {
  required DriveIntentLoader intentLoader,
  required WorkplaceMoveIntentConfig config,
  required DriveIntentImageAssets assets,
}) async {
  final outcome = await showDialog<DriveIntentOutcome>(
    context: context,
    useSafeArea: false,
    barrierDismissible: false,
    builder: (_) => DriveIntentWebViewModal(
      intentLoader: intentLoader,
      intentData: WorkplaceIntentDataBuilder.dataOf(config),
      imageAssets: assets,
      wideSize: const Size(800, 645),
      dismiss: DriveIntentModalDismiss.closeButtonOnly,
    ),
  );
  return switch (outcome) {
    DriveIntentOutcomeDone(:final document) => _moved(document),
    DriveIntentOutcomeFailed(:final error) => DriveMoveFailed(error),
    DriveIntentOutcomeCancelled() || null => const DriveMoveCancelled(),
  };
}

DriveMoveOutcome _moved(Object? document) {
  if (document is! List) return const DriveMoveFailed(FormatException('MOVE result is not a list'));
  final files = <DriveStoredFile>[];
  for (final entry in document) {
    final file = parseStoredFile(entry);
    if (file == null) return const DriveMoveFailed(FormatException('MOVE result entry has no id'));
    files.add(file);
  }
  return DriveMoveDone(files);
}
