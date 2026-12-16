import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_unreachable_error.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';

part 'drive_lookup_session_notifier.g.dart';

/// LOOKUPs started from one conversation view, one per email at a time.
/// Leaving the view disposes it: the running LOOKUP is cut and its answer dropped.
/// State = email keys with a LOOKUP running.
@riverpod
class DriveLookupSession extends _$DriveLookupSession {
  late DriveIntentCancelSignal _stop;
  final _targets = <String, DriveLookupTarget>{};
  final _running = <String, Future<void>>{};
  final _keywordRequested = <String>{};

  @override
  Set<String> build(DriveSaveScopeKey key) {
    _stop = DriveIntentCancelSignal();
    ref.onDispose(_stop.cancel);
    _targets.clear();
    _running.clear();
    return const {};
  }

  void register(DriveLookupTarget target) => _targets[target.emailKey] = target;

  /// Runs a LOOKUP for an email that has the `savedtodrive` keyword.
  void onOpen(DriveLookupTarget target) {
    register(target);
    if (target.hasKeyword && target.blobIds.isNotEmpty) {
      unawaited(ensure(target.emailKey));
    }
  }

  /// Completes with the LOOKUP of [emailKey]: the running one, a new one, or at once
  /// when the stored answer is fresh. Never throws.
  Future<void> ensure(String emailKey, {bool force = false}) {
    final target = _targets[emailKey];
    final platformUrl = _lookupPlatformUrl();
    if (target == null || platformUrl == null) return Future.value();
    final results = ref.read(saveToDriveResultsProvider.notifier);
    if (!force && results.isLookupFresh(emailKey, DateTime.now())) return Future.value();
    return _running[emailKey] ??= _run(target, platformUrl, results);
  }

  /// Null when the view is gone or the gates do not allow LOOKUP.
  Uri? _lookupPlatformUrl() {
    if (!ref.mounted) return null;
    final availability = ref.read(saveToDriveAvailabilityProvider);
    return availability.canLookup ? availability.platformUrl : null;
  }

  Future<void> _run(
    DriveLookupTarget target,
    Uri platformUrl,
    SaveToDriveResultsNotifier results,
  ) async {
    final emailKey = target.emailKey;
    state = {...state, emailKey};
    try {
      await _lookup(target, platformUrl, results);
    } catch (error, stack) {
      if (isDriveUnreachableError(error)) {
        logWarning('DriveLookupSession::run: Drive could not be reached: ${error.runtimeType}');
      } else {
        logError('DriveLookupSession::run: failed', exception: error, stackTrace: stack);
      }
    } finally {
      _running.remove(emailKey);
      if (ref.mounted) state = {...state}..remove(emailKey);
    }
  }

  Future<void> _lookup(
    DriveLookupTarget target,
    Uri platformUrl,
    SaveToDriveResultsNotifier results,
  ) async {
    final generation = results.generation;
    final startedAt = DateTime.now();
    final blobIdByRefId = <String, String>{};
    final references = <DriveAttachmentReference>[];
    for (final blobId in target.blobIds) {
      final reference = DriveAttachmentReference(
        accountId: target.accountId.id.value,
        emailId: target.emailId.id.value,
        blobId: blobId.value,
      );
      blobIdByRefId[reference.id] = blobId.value;
      references.add(reference);
    }
    final client = ref.read(driveIntentClientProvider);
    final answer = await ref.read(workplaceAccessModeRunnerProvider).runSession(
          platformUrl,
          BridgePolicy.noBearerReplay,
          (session) => client.lookup(session, platformUrl, references, cancel: _stop),
        );
    if (!ref.mounted) return;
    logInfo(
      'DriveLookupSession::lookup: ${answer.runtimeType}, '
      '${(references.length / DriveIntentClient.lookupChunkSize).ceil()} chunk(s), '
      '${DateTime.now().difference(startedAt).inMilliseconds} ms',
    );
    switch (answer) {
      case DriveLookupUnsupported():
        ref.read(saveToDriveSupportProvider.notifier).markUnsupported(WorkplaceAction.lookup);
      case DriveLookupAnswered(:final fileIdByRefId, :final unanswered):
        _store(target, results, generation, startedAt, unanswered.isEmpty, {
          for (final entry in fileIdByRefId.entries)
            if (blobIdByRefId[entry.key] case final blobId?) blobId: entry.value,
        });
    }
  }

  void _store(
    DriveLookupTarget target,
    SaveToDriveResultsNotifier results,
    int generation,
    DateTime startedAt,
    bool complete,
    Map<String, String?> fileIdByBlobId,
  ) {
    // No answer keeps the stored state and leaves the LOOKUP stale.
    if (fileIdByBlobId.isEmpty) return;
    final prefix = '${target.emailKey}/';
    results.writeLookup(
      EmailResultsScope(
        accountId: target.accountId,
        emailKey: target.emailKey,
        generation: generation,
      ),
      LookupAnswerBatch(
        fileIdByBlobId: fileIdByBlobId,
        startedAt: startedAt,
        answeredAt: DateTime.now(),
        complete: complete,
        savingBlobIds: {
          for (final blobKey in ref.read(driveSaveSessionProvider(key)).keys)
            if (blobKey.startsWith(prefix)) blobKey.substring(prefix.length),
        },
      ),
    );
    if (fileIdByBlobId.values.any((fileId) => fileId != null)) _markEmailSaved(target);
  }

  /// Best effort: a failed write is logged and the answer stays.
  void _markEmailSaved(DriveLookupTarget target) {
    if (target.hasKeyword || !_keywordRequested.add(target.emailKey)) return;
    unawaited(
      ref
          .read(savedToDriveKeywordRepositoryProvider)
          .addLabelToEmail(target.session, target.accountId, target.emailId, savedToDriveKeyword)
          .catchError((Object error, StackTrace stack) {
        if (isSavedToDriveKeywordRefused(error)) {
          logWarning('DriveLookupSession::markSavedToDrive: refused: $error');
          return;
        }
        _keywordRequested.remove(target.emailKey);
        logError('DriveLookupSession::markSavedToDrive: failed', exception: error, stackTrace: stack);
      }),
    );
  }
}
