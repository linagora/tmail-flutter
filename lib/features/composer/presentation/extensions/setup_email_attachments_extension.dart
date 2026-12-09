
import 'package:model/email/attachment.dart';
import 'package:model/email/email_action_type.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/email_attachment_classifier_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/list_shared_media_file_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';

extension SetupEmailAttachmentsExtension on ComposerController {

  void setupEmailAttachments(ComposerArguments arguments) {
    // A text share can carry files too, so shared files decide, not the action type.
    final sharedFiles = arguments.listSharedMediaFile;
    if (sharedFiles != null && sharedFiles.isNotEmpty) {
      _uploadAttachmentFromFileShare(sharedFiles);
      return;
    }
    if (currentEmailActionType == EmailActionType.composeFromFileShared) return;

    final resolved = _resolveAttachmentsFromArguments(arguments);
    initAttachmentsAndInlineImages(
      attachments: resolved.attachments,
      inlineImages: resolved.inlineImages,
    );
  }

  ({List<Attachment>? attachments, List<Attachment>? inlineImages})
      _resolveAttachmentsFromArguments(ComposerArguments arguments) {
    if (currentEmailActionType == EmailActionType.editSendingEmail) {
      final email = arguments.sendingEmail?.email;
      if (email == null) return (attachments: null, inlineImages: null);
      final presentationAttachments = email.toPresentationAttachments();
      return (
        attachments: presentationAttachments.attachments,
        inlineImages: presentationAttachments.inlineImages,
      );
    }
    if (_shouldPreserveAttachments) {
      return (
        attachments: arguments.attachments,
        inlineImages: arguments.inlineImages,
      );
    }
    return (attachments: null, inlineImages: null);
  }

  bool get _shouldPreserveAttachments => const {
    EmailActionType.reply,
    EmailActionType.replyToList,
    EmailActionType.replyAll,
    EmailActionType.forward,
    EmailActionType.reopenComposerBrowser,
    EmailActionType.restoreComposerFromPersistentCache,
  }.contains(currentEmailActionType);

  Future<void> _uploadAttachmentFromFileShare(List<SharedMediaFile> listSharedMediaFile) async {
    final listFileInfo = listSharedMediaFile.toListFileInfo(isShared: true);

    await attachmentUploadValidationService.validateFiles(
      files: listFileInfo,
      onAllowed: () => uploadAttachmentsAction(pickedFiles: listFileInfo));
  }
}