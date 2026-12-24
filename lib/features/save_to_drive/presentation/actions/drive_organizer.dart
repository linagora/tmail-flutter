import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_in_run.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/feedback/save_to_drive_feedback.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

/// Moves the files a queue run saved, through Drive's folder picker (MOVE).
/// Built with its dependencies so a toast pill can still run it after the view is gone.
class DriveOrganizer {
  final DriveIntentClient client;
  final WorkplaceAccessModeRunner runner;
  final SaveToDriveResultsNotifier results;
  final Uri platformUrl;

  const DriveOrganizer({
    required this.client,
    required this.runner,
    required this.results,
    required this.platformUrl,
  });

  // One picker at a time: a second pill tap must not stack another MOVE.
  static bool _open = false;

  Future<void> organize(BuildContext context, List<SavedInRun> saved) async {
    if (_open || saved.isEmpty) return;
    // A pill outlives the account that made it: never open another account's Drive.
    if (!results.isCurrent(saved.first.scope)) return;
    _open = true;
    final DriveMoveOutcome outcome;
    try {
      outcome = await _move(context, saved);
    } finally {
      _open = false;
    }
    // Drive already moved the files: record them even when the host is gone.
    if (outcome case DriveMoveDone(:final files)) _recordMoved(saved, files);
    if (!context.mounted) return;
    _report(context, saved, outcome);
  }

  void _report(BuildContext context, List<SavedInRun> saved, DriveMoveOutcome outcome) {
    switch (outcome) {
      case DriveMoveDone(:final files):
        showMovedFeedback(context, files.isEmpty ? null : files.first.path);
      case DriveMoveDoneUnreadable():
        // Drive moved the files: say so, with no path and no Retry.
        showMovedFeedback(context, null);
      case DriveMoveFailed():
        showOrganizeFailed(context, () => organize(context, saved));
      case DriveMoveCancelled():
        break;
    }
  }

  Future<DriveMoveOutcome> _move(BuildContext context, List<SavedInRun> saved) async {
    final config = WorkplaceMoveIntentConfig(
      fileIds: [for (final item in saved) item.file.fileId],
      defaultDirId: saved.first.file.dirId,
      confirmLabel: AppLocalizations.of(context).saveTo,
      theme: Theme.of(context).brightness == Brightness.dark
          ? WorkplaceTheme.dark
          : WorkplaceTheme.light,
    );
    try {
      return await runner.run(
        platformUrl,
        WorkplaceClosureCall(
          BridgePolicy.noBearerReplay,
          (mode) => client.move(context, mode, platformUrl, config),
        ),
      );
    } catch (error, stack) {
      logError('DriveOrganizer::move: failed', exception: error, stackTrace: stack);
      return DriveMoveFailed(error);
    }
  }

  /// MOVE keeps file IDs: a returned file replaces the stored one with the same ID.
  void _recordMoved(List<SavedInRun> saved, List<DriveStoredFile> moved) {
    final byId = {for (final file in moved) file.fileId: file};
    final now = DateTime.now();
    for (final item in saved) {
      final file = byId[item.file.fileId];
      if (file != null) results.writeSaveOutcome(item.scope, item.blobId, item.movedTo(file, now));
    }
  }
}
