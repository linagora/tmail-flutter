import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/email/presentation/extensions/attachment_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/attachment_item_widget.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_chip_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/actions/open_file_in_drive.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_chip_state_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';

/// Attachment chip with a Save to Drive action; the file keeps its normal
/// view and download actions.
class SaveToDriveAttachmentChip extends ConsumerWidget {
  const SaveToDriveAttachmentChip({
    super.key,
    required this.attachment,
    required this.email,
    required this.imagePaths,
    this.downloadAttachmentAction,
    this.viewAttachmentAction,
    this.singleEmailControllerTag,
  });

  final Attachment attachment;
  final PresentationEmail email;
  final ImagePaths imagePaths;
  final OnDownloadAttachmentFileAction? downloadAttachmentAction;
  final OnViewAttachmentFileAction? viewAttachmentAction;
  final String? singleEmailControllerTag;

  /// A file with a blob that is not an inline part of the message body.
  static bool isEligible(Attachment attachment) =>
      attachment.blobId != null && !attachment.isDispositionInlined();

  /// Eligible, and its Drive reference fits ADR-0118's limit.
  static bool canReference(Attachment attachment, AccountId accountId, EmailId emailId) =>
      isEligible(attachment) &&
      DriveAttachmentReference(
        accountId: accountId.id.value,
        emailId: emailId.id.value,
        blobId: attachment.blobId!.value,
      ).isValid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Get.isRegistered<SingleEmailController>(tag: singleEmailControllerTag)) {
      return _buildChip(context, ref, isLoading: false);
    }
    final controller = Get.find<SingleEmailController>(tag: singleEmailControllerTag);
    return Obx(() {
      final blobId = attachment.blobId;
      final isLoading = blobId != null &&
          !EmailUtils.checkingIfAttachmentActionIsEnabled(
            controller.attachmentsViewState[blobId],
          );
      return _buildChip(context, ref, isLoading: isLoading);
    });
  }

  /// While a view or download runs, taps are ignored as on the plain item.
  Widget _buildChip(BuildContext context, WidgetRef ref, {required bool isLoading}) {
    final l = AppLocalizations.of(context);
    final scopeKey = DriveSaveScope.maybeOf(context);
    final availability = ref.watch(saveToDriveAvailabilityProvider);
    final account = availability.account;
    final emailId = email.id;
    final blobId = attachment.blobId?.value;
    final showsDrive = scopeKey != null &&
        account != null &&
        blobId != null &&
        emailId != null &&
        availability.showsDriveUi &&
        canReference(attachment, account.accountId, emailId);
    final canSave = showsDrive && availability.canSave;
    final emailKey = showsDrive
        ? SaveToDriveTarget.emailKeyOf(account.accountId, emailId)
        : null;
    final driveState = showsDrive
        ? ref.watch(saveToDriveChipStateProvider(
            scopeKey,
            DriveChipKey(
              emailKey: emailKey!,
              blobId: blobId,
              hasKeyword: email.keywords?[savedToDriveKeyword] == true,
            ),
          ))
        : LinagoraAttachmentDriveState.idle;
    final fileId = availability.canLookup && driveState == LinagoraAttachmentDriveState.saved
        ? ref.watch(saveToDriveResultsProvider.select(
            (results) => results[emailKey]?.blobs[blobId]?.fileId,
          ))
        : null;

    return LinagoraAttachmentChip(
      data: LinagoraAttachmentChipData(
        name: attachment.generateFileName(),
        fileIcon: isLoading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : SvgPicture.asset(
                attachment.getIcon(imagePaths),
                width: 16,
                height: 16,
              ),
        driveState: driveState,
      ),
      saveLabel: l.saveToDrive,
      checkingLabel: l.checkingTwakeDrive,
      savingLabel: l.savingToTwakeDrive,
      savedLabel: l.savedToTwakeDrive,
      downloadLabel: l.download,
      onTap: isLoading
          ? null
          : () => (viewAttachmentAction ?? downloadAttachmentAction)?.call(attachment),
      onDownload: isLoading ? null : () => downloadAttachmentAction?.call(attachment),
      onSave: canSave
          ? () => ref.read(driveSaveSessionProvider(scopeKey).notifier).saveOne(
                SaveToDriveTarget(
                  session: account.session,
                  accountId: account.accountId,
                  emailId: emailId,
                  attachment: attachment,
                  keywords: email.keywords,
                ),
              )
          : null,
      openInDriveLabel: fileId != null ? l.seeInDrive : null,
      onOpenInDrive: fileId != null
          ? () => openFileInDrive(ref, availability.platformUrl!, fileId)
          : null,
    );
  }
}
