import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';

/// Asks the conversation view's LOOKUP session to check the shown email's
/// attachments once when it shows. The session decides whether a LOOKUP runs.
class DriveLookupOnOpen extends ConsumerStatefulWidget {
  const DriveLookupOnOpen({
    super.key,
    required this.email,
    required this.attachments,
    required this.child,
  });

  final PresentationEmail email;
  final List<Attachment> attachments;
  final Widget child;

  @override
  ConsumerState<DriveLookupOnOpen> createState() => _DriveLookupOnOpenState();
}

class _DriveLookupOnOpenState extends ConsumerState<DriveLookupOnOpen> {
  String? _opened;
  DriveLookupAsked? _asked;
  String? _askedEmail;

  /// The list email can still lack the keyword a save of this session wrote on the server.
  Map<KeyWordIdentifier, bool>? _keywordsOf(AccountId accountId, EmailId emailId) {
    final saved = ref
            .read(saveToDriveResultsProvider)[SaveToDriveTarget.emailKeyOf(accountId, emailId)]
            ?.hasSaved ??
        false;
    return saved ? {...?widget.email.keywords, savedToDriveKeyword: true} : widget.email.keywords;
  }

  @override
  Widget build(BuildContext context) {
    final scopeKey = DriveSaveScope.maybeOf(context);
    final availability = ref.watch(saveToDriveAvailabilityProvider);
    final account = availability.account;
    final emailId = widget.email.id;
    if (scopeKey != null && account != null && emailId != null && availability.gatesHold) {
      final target = DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: emailId,
        blobIds: [
          for (final attachment in widget.attachments)
            if (SaveToDriveAttachmentChip.canReference(attachment, account.accountId, emailId))
              attachment.blobId!,
        ],
        keywords: _keywordsOf(account.accountId, emailId),
      );
      final openedKey = '${scopeKey.anchorId}|${target.emailKey}|${target.hasKeyword}|${target.blobIds.length}';
      if (openedKey != _opened) {
        _opened = openedKey;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _asked = ref.read(driveLookupAskedProvider(scopeKey).notifier);
          _askedEmail = target.emailKey;
          ref.read(driveLookupSessionProvider(scopeKey).notifier).onOpen(target);
        });
      }
    } else {
      // Re-enabling then runs onOpen again, so freshness applies.
      _opened = null;
    }
    return widget.child;
  }

  @override
  void dispose() {
    final email = _askedEmail;
    if (email != null) _asked?.unmarkLater(email);
    super.dispose();
  }
}
