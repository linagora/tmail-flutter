import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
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

  @override
  Widget build(BuildContext context) {
    final scopeKey = DriveSaveScope.maybeOf(context);
    final availability = ref.watch(saveToDriveAvailabilityProvider);
    final account = availability.account;
    final emailId = widget.email.id;
    if (scopeKey != null && account != null && emailId != null && availability.canLookup) {
      final target = DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: emailId,
        blobIds: [
          for (final attachment in widget.attachments)
            if (SaveToDriveAttachmentChip.canReference(attachment, account.accountId, emailId))
              attachment.blobId!,
        ],
        keywords: widget.email.keywords,
      );
      final openedKey = '${scopeKey.anchorId}|${target.emailKey}|${target.hasKeyword}|${target.blobIds.length}';
      if (openedKey != _opened) {
        _opened = openedKey;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.read(driveLookupSessionProvider(scopeKey).notifier).onOpen(target);
        });
      }
    } else {
      // Re-enabling then runs onOpen again, so freshness applies.
      _opened = null;
    }
    return widget.child;
  }
}
