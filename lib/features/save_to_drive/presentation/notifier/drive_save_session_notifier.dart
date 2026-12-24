import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/handle_urgent_exception.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_url_mint.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_unreachable_error.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_one_end.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_in_run.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/state/mint_blob_url_state.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/actions/drive_organizer.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/feedback/save_to_drive_feedback.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

part 'drive_save_session_notifier.g.dart';

/// Saves started from one conversation view, one after another in tap order.
/// Leaving the view disposes it: the running upload is cut and nothing shows.
@riverpod
class DriveSaveSession extends _$DriveSaveSession with InteractorConsumer {
  final _stop = DriveIntentCancelSignal();
  Future<void> _tail = Future.value();
  final _keywordRequested = <String>{};
  final _emailsAskedThisRun = <String>{};
  final _savedThisRun = <SavedInRun>[];

  @override
  Map<String, BlobActivity> build(DriveSaveScopeKey key) {
    ref.onDispose(_stop.cancel);
    return const {};
  }

  void saveOne(SaveToDriveTarget target) {
    final blobId = target.attachment.blobId;
    if (blobId == null || state.containsKey(target.blobKey)) return;
    final results = ref.read(saveToDriveResultsProvider.notifier);
    if (results.resultOf(target.emailKey, blobId.value)?.showsSaved == true) return;
    final generation = results.generation;
    final EmailRepository emailRepository;
    try {
      emailRepository = ref.read(savedToDriveKeywordRepositoryProvider);
    } catch (error, stack) {
      // Read before queueing: a chip left queued would never leave that state.
      logError('DriveSaveSession::saveOne: no email repository', exception: error, stackTrace: stack);
      return;
    }
    state = {...state, target.blobKey: BlobActivity.queued};
    final support = ref.read(saveToDriveSupportProvider.notifier);
    _tail = _tail.then((_) => _run(target, results, support, emailRepository, generation));
  }

  /// Never throws, so one failed save cannot stop the saves queued behind it.
  Future<void> _run(
    SaveToDriveTarget target,
    SaveToDriveResultsNotifier results,
    SaveToDriveSupportNotifier support,
    EmailRepository emailRepository,
    int generation,
  ) async {
    if (!ref.mounted || _stop.isCancelled) return;
    var feedbackShown = false;
    try {
      // Still queued while Drive is asked: a hit must be able to mark it saved.
      if (await _isSavedAlready(target, results)) return;
      if (!ref.mounted) return;
      state = {...state, target.blobKey: BlobActivity.saving};
      final end = await _save(target);
      final outcome = end.outcome;
      // Results outlive the view: a save that finished while leaving is kept.
      if (end.marksUnsupported) support.markUnsupported(WorkplaceAction.upload);
      if (end.marksDriveMissing) support.markUnsupported(WorkplaceAction.lookup);
      if (outcome != null) _writeOutcome(results, target, outcome, generation);
      if (outcome is DriveUploadSaved || outcome is DriveUploadSavedUnreferenced) {
        _markEmailSaved(emailRepository, target);
        final scope = EmailResultsScope(
          accountId: target.accountId,
          emailKey: target.emailKey,
          generation: generation,
        );
        final saved = SavedInRun.of(scope, target.attachment.blobId!.value, outcome!);
        if (saved != null) _savedThisRun.add(saved);
      }
      if (!ref.mounted) return;
      final context = currentOverlayContext;
      if (context != null && context.mounted) {
        // Organize moves what is saved so far: only the run's last toast offers it.
        feedbackShown = showSaveOneFeedback(
          context,
          outcome: outcome,
          cause: end.cause,
          onOrganize: state.length == 1 ? _organizeCallback(context, results) : null,
        );
      }
    } catch (error, stack) {
      logError('DriveSaveSession::run: failed', exception: error, stackTrace: stack);
    } finally {
      if (ref.mounted) {
        state = {...state}..remove(target.blobKey);
        if (state.isEmpty) {
          if (!feedbackShown) _offerOrganizeAtRunEnd(results);
          _emailsAskedThisRun.clear();
          _savedThisRun.clear();
        }
      }
    }
  }

  /// The last file ended with no toast of its own (LOOKUP hit, silent end): Organize still shows.
  void _offerOrganizeAtRunEnd(SaveToDriveResultsNotifier results) {
    try {
      final context = currentOverlayContext;
      if (_savedThisRun.isEmpty || context == null || !context.mounted) return;
      final shown = _savedThisRun.firstWhere((s) => s.unreferenced, orElse: () => _savedThisRun.last);
      showSaveOneFeedback(
        context,
        outcome: shown.outcome,
        onOrganize: _organizeCallback(context, results),
      );
    } catch (error, stack) {
      logError('DriveSaveSession::offerOrganize: failed', exception: error, stackTrace: stack);
    }
  }

  /// The files saved so far in this run, frozen now: the pill may be tapped after the run ends.
  VoidCallback? _organizeCallback(BuildContext context, SaveToDriveResultsNotifier results) {
    final platformUrl = ref.read(saveToDriveAvailabilityProvider).platformUrl;
    if (_savedThisRun.isEmpty || platformUrl == null) return null;
    final organizer = DriveOrganizer(
      client: ref.read(driveIntentClientProvider),
      runner: ref.read(workplaceAccessModeRunnerProvider),
      results: results,
      platformUrl: platformUrl,
    );
    final saved = List.of(_savedThisRun);
    return () => unawaited(organizer.organize(context, saved));
  }

  /// Best effort: a failed write is logged and the save result stays.
  void _markEmailSaved(EmailRepository repository, SaveToDriveTarget target) {
    final alreadySet = target.keywords?[savedToDriveKeyword] == true;
    if (alreadySet || !_keywordRequested.add(target.emailKey)) return;
    Future<void> write() => repository.addLabelToEmail(
          target.session,
          target.accountId,
          target.emailId,
          savedToDriveKeyword,
        );
    unawaited(
      // One immediate retry: a single-attachment email has no later save to retry on.
      write()
          .catchError((Object error, StackTrace stack) =>
              isSavedToDriveKeywordRefused(error) || isUrgentException(error)
                  ? Future<void>.error(error, stack)
                  : write())
          .catchError((Object error, StackTrace stack) {
        if (isSavedToDriveKeywordRefused(error)) {
          // The server refuses it again on every try, so the email stays requested.
          logWarning('DriveSaveSession::markSavedToDrive: refused: $error');
          return;
        }
        // A transient failure must not block the keyword on the next save.
        _keywordRequested.remove(target.emailKey);
        logError('DriveSaveSession::markSavedToDrive: failed', exception: error, stackTrace: stack);
        // A 401 takes the user to re-login, like the blob URL mint (ADR-0103).
        handleUrgentExceptionIfNeeded(exception: error);
      }),
    );
  }

  void _writeOutcome(
    SaveToDriveResultsNotifier results,
    SaveToDriveTarget target,
    DriveUploadOutcome outcome,
    int generation,
  ) {
    final now = DateTime.now();
    final result = blobResultOf(outcome, now);
    if (result == null) return;
    final blobId = target.attachment.blobId!.value;
    results.writeSaveOutcome(
      EmailResultsScope(
        accountId: target.accountId,
        emailKey: target.emailKey,
        generation: generation,
      ),
      blobId,
      result,
    );
    if (result is BlobNotConfirmedResult && ref.mounted) {
      ref
          .read(driveLookupSessionProvider(key).notifier)
          .scheduleRecovery(target.accountId, target.emailKey, blobId, result.dispatchedAt);
    }
  }

  /// Waits for the file's recovery LOOKUP, then, once per email in a run, for its LOOKUP
  /// (the stored answer when fresh, the running one, or a new one). No answer permits saving.
  Future<bool> _isSavedAlready(
    SaveToDriveTarget target,
    SaveToDriveResultsNotifier results,
  ) async {
    final lookup = ref.read(driveLookupSessionProvider(key).notifier);
    await lookup.recoveryOf(target.blobKey);
    if (_emailsAskedThisRun.add(target.emailKey)) {
      await lookup.ensure(target.emailKey, forBlob: target.blobKey);
    }
    if (!ref.mounted || _stop.isCancelled) return true;
    return results.resultOf(target.emailKey, target.attachment.blobId!.value)?.showsSaved == true;
  }

  Future<SaveOneEnd> _save(SaveToDriveTarget target) async {
    try {
      final platformUrl = ref.read(saveToDriveAvailabilityProvider).platformUrl;
      final blobId = target.attachment.blobId;
      if (platformUrl == null || blobId == null) {
        return const SaveOneNotStarted(SaveToDriveFailureCause.unavailable);
      }
      final minted = await _mint(target, blobId);
      final url = minted.url;
      if (url == null) return minted.end!;

      final request = DriveUploadRequest(
        url: url,
        name: target.attachment.generateFileName(),
        reference: DriveAttachmentReference(
          accountId: target.accountId.id.value,
          emailId: target.emailId.id.value,
          blobId: blobId.value,
        ),
        expectedSize: target.attachment.size?.value.toInt(),
      );
      final client = ref.read(driveIntentClientProvider);
      final outcome = await ref
          .read(workplaceAccessModeRunnerProvider)
          .run(
            platformUrl,
            WorkplaceClosureCall(
              BridgePolicy.noBearerReplay,
              (mode) => client.upload(mode, platformUrl, request, cancel: _stop),
            ),
          );
      final end = SaveOneUploaded(outcome);
      final cause = end.cause;
      if (cause != null) logWarning('DriveSaveSession::save: not saved (${cause.name})');
      return end;
    } catch (error, stack) {
      if (isDriveUnreachableError(error)) {
        logWarning('DriveSaveSession::save: Drive could not be reached: ${error.runtimeType}');
      } else {
        logError('DriveSaveSession::save: failed', exception: error, stackTrace: stack);
      }
      return const SaveOneNotStarted(SaveToDriveFailureCause.unreachable);
    }
  }

  /// The URL, or the end of the save when none could be minted.
  Future<({Uri? url, SaveOneEnd? end})> _mint(SaveToDriveTarget target, Id blobId) async {
    BlobUrlMint? mint;
    Object? failure;
    await consumeInteractor(InteractorConsumeRequest(
      run: () => ref
          .read(mintBlobUrlInteractorProvider)
          .execute(target.session, target.accountId, blobId)
          .last,
      isStale: () => !ref.mounted,
      onSuccess: (success) {
        if (success is MintBlobUrlSuccess) mint = success.mint;
      },
      onFailure: (error, _) => failure = error,
    ));
    if (!ref.mounted) return (url: null, end: const SaveOneSilent());
    if (failure != null) {
      // consumeInteractor logged it, and an urgent error (re-login) already took over.
      return (
        url: null,
        end: isUrgentException(failure)
            ? const SaveOneSilent()
            : const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
      );
    }
    return switch (mint) {
      BlobUrlMinted(:final url) => (url: url, end: null),
      BlobUrlRefused(:final reason) => _notMinted(
          'refused (${reason.type})',
          const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
        ),
      BlobUrlNotSupported() => _notMinted(
          'not supported',
          const SaveOneNotStarted(SaveToDriveFailureCause.unavailable, unsupported: true),
        ),
      BlobUrlTimedOut() => _notMinted(
          'timed out',
          const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
        ),
      null => (url: null, end: const SaveOneSilent()),
    };
  }

  ({Uri? url, SaveOneEnd? end}) _notMinted(String why, SaveOneEnd end) {
    logWarning('DriveSaveSession::mint: $why');
    return (url: null, end: end);
  }
}
