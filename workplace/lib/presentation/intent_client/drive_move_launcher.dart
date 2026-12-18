import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';

import '../../data/model/workplace_intent_data_builder.dart';
import '../../domain/entity/drive_move_outcome.dart';
import '../../domain/entity/drive_stored_file.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../mixin/drive_intent_message_handler_mixin.dart';
import '../model/drive_intent_image_assets.dart';
import '../view/drive_intent_web_view_modal.dart';
import 'drive_stored_file_parser.dart';

Future<DriveMoveOutcome> launchDriveMove(
  BuildContext context, {
  required DriveIntentLoader intentLoader,
  required WorkplaceMoveIntentConfig config,
}) async {
  final images = ImagePaths();
  try {
    final outcome = await showDialog<DriveMoveOutcome>(
      context: context,
      useSafeArea: false,
      barrierDismissible: false,
      builder: (_) => DriveIntentWebViewModal.move(
        intentLoader: intentLoader,
        intentData: WorkplaceIntentDataBuilder.dataOf(config),
        parseMoveResult: _moved,
        imageAssets: DriveIntentImageAssets(
          driveLogo: images.twakeDriveLogo,
          closeIcon: images.icClose,
          searchIcon: images.icSearchBar,
        ),
        wideSize: const Size(800, 645),
      ),
    );
    return outcome ?? const DriveMoveCancelled();
  } catch (error, stack) {
    logError('launchDriveMove: dialog failed', exception: error, stackTrace: stack);
    return DriveMoveFailed(error);
  }
}

DriveMoveOutcome _moved(Object? document) {
  // Accept a list of moved documents or a single document.
  final entries = switch (document) {
    List() => document,
    Map() => [document],
    _ => null,
  };
  if (entries == null) {
    return const DriveMoveDoneUnreadable(FormatException('MOVE result is not a document'));
  }
  final files = <DriveStoredFile>[];
  for (final entry in entries) {
    final file = parseStoredFile(entry);
    if (file == null) {
      return const DriveMoveDoneUnreadable(FormatException('MOVE result entry has no id'));
    }
    files.add(file);
  }
  return DriveMoveDone(files);
}
