import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/email_property.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/restricted_distribution_composer_extension.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';

/// Reads back what a reopened draft answers, to keep or release its restricted distribution lock.
extension DraftAnsweringComposerExtension on ComposerController {
  /// Reads the answered email again, the source of truth, so that a reply turned
  /// restricted by hand stays free. Without `X-Twake-Answering`, `In-Reply-To` alone locks.
  Future<void> releaseRestrictedDistributionOfDraft({required bool hasInReplyTo}) async {
    if (!isRestrictedDistributionRequired) return;
    final answered = answering;
    final isRequired = switch (answered) {
      null => hasInReplyTo,
      _ when answered == EmailAnswering.unknown => true,
      // A forward is never locked, whatever email it carries.
      _ when answered.keyword == EmailAnswering.forwardedKeyword => false,
      _ => await _isRestrictedEmailOnServer(answered.emailId),
    };
    if (isRequired || isClosed) return;
    Get.find<ComposerRestrictedDistributionSource>().setRequired(composerId, false);
  }

  Future<bool> _isRestrictedEmailOnServer(EmailId emailId) async {
    final answeredEmail = await _readEmail(emailId, Properties({EmailProperty.keywords}));
    return answeredEmail == null || RestrictedDistribution.hasRestrictedKeyword(answeredEmail.keywords);
  }

  /// Null when [emailId] cannot be read, so that every caller fails closed.
  Future<PresentationEmail?> _readEmail(EmailId emailId, Properties properties, {bool skipCache = false}) async {
    final session = mailboxDashBoardController.sessionCurrent;
    final accountId = composerAccountId;
    if (session == null || accountId == null) return null;
    try {
      final state = await Get.find<GetEmailByIdInteractor>()
          .execute(session, accountId, emailId, properties: properties, skipCache: skipCache)
          .last;
      return state.fold<PresentationEmail?>((_) => null, (success) => success is GetEmailByIdSuccess ? success.email : null);
    } catch (e) {
      logWarning('DraftAnsweringComposerExtension::_readEmail: $e');
      return null;
    }
  }

  /// Takes what a reopened draft answers from its content. A cached draft can come
  /// without its headers, which proves nothing, so they are read from the server.
  void setupAnsweringOfDraft(Email? draft) {
    if (currentEmailActionType != EmailActionType.editDraft) return;
    if (_hasAnsweringHeaders(draft)) {
      _applyAnsweringOfDraft(draft!);
    } else {
      unawaited(resolveAnsweringOfDraft());
    }
  }

  // Longer than a slow header read, short enough that a silent server does not hold the save.
  static const _answeringLookupWait = Duration(seconds: 10);

  /// To call before a save reads the editor, so that text typed meanwhile is saved too.
  /// A lookup that never ends counts as failed: the draft is saved locked.
  Future<void> waitForAnsweringOfDraft() =>
      resolveAnsweringOfDraft().timeout(_answeringLookupWait, onTimeout: () {});

  /// Reads what a locked draft answers from the server while it is unknown, so that
  /// a save keeps it instead of writing the unknown email.
  Future<void> resolveAnsweringOfDraft() async {
    final draftId = _draftIdWithUnknownAnswering;
    if (draftId == null) return;
    final draft = await _readEmail(draftId, Properties({EmailProperty.headers}), skipCache: true);
    final headers = draft?.emailHeader ?? const <EmailHeader>[];
    if (headers.isEmpty || !_isAnsweringStillUnknown) return;
    _applyAnsweringOfDraft(Email(headers: headers.toSet()));
  }

  /// Null unless this is a locked draft that does not know yet what it answers.
  EmailId? get _draftIdWithUnknownAnswering {
    if (currentEmailActionType != EmailActionType.editDraft || !_isLockedWithUnknownAnswering) return null;
    // Each save replaces the draft, so the opened one is gone after the first.
    return emailIdEditing ?? composerArguments.value?.presentationEmail?.id;
  }

  bool get _isLockedWithUnknownAnswering => isRestrictedDistributionRequired && _isAnsweringStillUnknown;

  bool get _isAnsweringStillUnknown => answering == null && !isClosed;

  bool _hasAnsweringHeaders(Email? draft) =>
      draft?.headers?.isNotEmpty == true || EmailAnswering.fromEmail(draft) != null;

  void _applyAnsweringOfDraft(Email draft) {
    final hasInReplyTo = EmailAnswering.hasInReplyTo(draft);
    // A locked draft with only an In-Reply-To is settled as unknown, so no save looks it up again.
    answering = EmailAnswering.fromEmail(draft) ??
        (isRestrictedDistributionRequired && hasInReplyTo ? EmailAnswering.unknown : null);
    unawaited(releaseRestrictedDistributionOfDraft(hasInReplyTo: hasInReplyTo));
  }
}
