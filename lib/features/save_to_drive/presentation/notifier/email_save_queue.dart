import 'dart:collection';

import 'package:equatable/equatable.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_one_end.dart';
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

/// The files of one email that wait for, or run in, one queue run. Ends each file once.
class EmailSaveQueue {
  EmailSaveQueue(this.emailKey);

  final String emailKey;
  final DriveIntentCancelSignal cancel = DriveIntentCancelSignal();
  bool askedDrive = false;

  /// The Workplace address of this run, null until it starts.
  Uri? platformUrl;

  final Queue<QueuedSave> _pending = Queue();
  final List<SavedInRun> _savedFiles = [];
  int _done = 0;
  int _total = 0;
  int _saved = 0;
  int _savedUnreferenced = 0;
  int _notSaved = 0;
  int _notConfirmed = 0;
  bool _inHand = false;
  bool _userStop = false;
  SaveToDriveFailureCause? _firstCause;
  SaveToDriveFailureCause? _stopCause;
  DriveUploadOutcome? _lastOutcome;

  bool get hasPending => _pending.isNotEmpty;
  int get done => _done;
  int get total => _total;
  DriveUploadOutcome? get lastOutcome => _lastOutcome;

  /// The only files this run's Organize may move.
  List<SavedInRun> get savedFiles => List.of(_savedFiles);

  void add(QueuedSave item) {
    _pending.add(item);
    _total++;
  }

  /// The next file, in hand until [ended], [foundSaved] or [cut].
  QueuedSave take() {
    _inHand = true;
    return _pending.removeFirst();
  }

  /// A silent end is done but not counted.
  void ended(SaveOneEnd end, SavedInRun? saved) {
    if (!_endFile()) return;
    if (end is! SaveOneSilent) _count(end.outcome, end.cause);
    if (saved != null) _savedFiles.add(saved);
  }

  /// Drive already holds the file: done, not counted.
  void foundSaved() => _endFile();

  /// A Stop during the LOOKUP, or a throw: not saved.
  void cut() {
    if (_endFile()) _notSaved++;
  }

  bool _endFile() {
    if (!_inHand) return false;
    _inHand = false;
    _done++;
    return true;
  }

  /// The files a stop takes out of the queue count as not saved.
  List<QueuedSave> stopByUser() {
    _userStop = true;
    return dropPending();
  }

  List<QueuedSave> stopOn(SaveToDriveFailureCause cause) {
    _stopCause = cause;
    return dropPending();
  }

  List<QueuedSave> dropPending() {
    final dropped = discard();
    _notSaved += dropped.length;
    return dropped;
  }

  /// A waiting queue ends without a report.
  List<QueuedSave> discard() {
    final dropped = _pending.toList();
    _pending.clear();
    return dropped;
  }

  /// The Workplace session could not be opened or failed.
  void failSession() => _firstCause ??= SaveToDriveFailureCause.unreachable;

  void _count(DriveUploadOutcome? outcome, SaveToDriveFailureCause? cause) {
    _lastOutcome = outcome;
    _firstCause ??= cause;
    switch (outcome) {
      case DriveUploadSaved():
        _saved++;
      case DriveUploadSavedUnreferenced():
        _saved++;
        _savedUnreferenced++;
      case DriveUploadUnconfirmed():
        _notConfirmed++;
      default:
        _notSaved++;
    }
  }

  SaveRunSummary get summary => SaveRunSummary(
        saved: _saved,
        savedUnreferenced: _savedUnreferenced,
        notSaved: _notSaved,
        notConfirmed: _notConfirmed,
        cause: _userStop ? null : (_stopCause ?? _firstCause),
        userStop: _userStop,
        stopped: _stopCause != null,
      );
}
