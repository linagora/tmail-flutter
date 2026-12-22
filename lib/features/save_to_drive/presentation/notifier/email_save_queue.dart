import 'dart:collection';

import 'package:equatable/equatable.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_in_run.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

/// A file waiting in a queue, with the results generation seen when it was asked for.
typedef QueuedSave = ({SaveToDriveTarget target, int generation});

/// What a queue run did, as the run toast reports it.
class SaveRunSummary with EquatableMixin {
  final int saved;
  final int savedUnreferenced;
  final int notSaved;
  final int notConfirmed;

  /// The stop cause, else the first failure. Null when the user stopped the run.
  final SaveToDriveFailureCause? cause;
  final bool userStop;

  /// Full Drive, forbidden or unsupported UPLOAD ended the run.
  final bool stopped;

  const SaveRunSummary({
    required this.saved,
    required this.savedUnreferenced,
    required this.notSaved,
    required this.notConfirmed,
    required this.cause,
    required this.userStop,
    required this.stopped,
  });

  int get counted => saved + notSaved + notConfirmed;

  /// Nothing started, or every file was skipped: no toast.
  bool get isEmpty => counted == 0;

  bool get hasFailure => notSaved + notConfirmed > 0;

  @override
  List<Object?> get props =>
      [saved, savedUnreferenced, notSaved, notConfirmed, cause, userStop, stopped];
}

/// The files of one email that wait for, or run in, one queue run.
class EmailSaveQueue {
  EmailSaveQueue(this.emailKey);

  final String emailKey;
  final Queue<QueuedSave> pending = Queue();
  final DriveIntentCancelSignal cancel = DriveIntentCancelSignal();

  /// The only files this run's Organize may move.
  final List<SavedInRun> savedFiles = [];

  int done = 0;
  int total = 0;
  int saved = 0;
  int savedUnreferenced = 0;
  int notSaved = 0;
  int notConfirmed = 0;
  bool askedDrive = false;
  bool userStop = false;
  SaveToDriveFailureCause? firstCause;
  SaveToDriveFailureCause? stopCause;
  DriveUploadOutcome? lastOutcome;

  void add(QueuedSave item) {
    pending.add(item);
    total++;
  }

  /// Counts one finished file. A file that was only skipped is not counted.
  void count(DriveUploadOutcome? outcome, SaveToDriveFailureCause? cause) {
    lastOutcome = outcome;
    firstCause ??= cause;
    switch (outcome) {
      case DriveUploadSaved():
        saved++;
      case DriveUploadSavedUnreferenced():
        saved++;
        savedUnreferenced++;
      case DriveUploadUnconfirmed():
        notConfirmed++;
      default:
        notSaved++;
    }
  }

  SaveRunSummary get summary => SaveRunSummary(
        saved: saved,
        savedUnreferenced: savedUnreferenced,
        notSaved: notSaved,
        notConfirmed: notConfirmed,
        cause: userStop ? null : (stopCause ?? firstCause),
        userStop: userStop,
        stopped: stopCause != null,
      );
}
