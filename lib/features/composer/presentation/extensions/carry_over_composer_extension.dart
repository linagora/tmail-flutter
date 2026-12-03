import 'package:core/utils/platform_info.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/auto_create_tag_for_recipients_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';

typedef CarriedOverComposer = ({ComposerArguments arguments, List<String> droppedAttachmentNames});

class ComposerBodyNotLoadedException implements Exception {
  const ComposerBodyNotLoadedException();
}

extension CarryOverComposerExtension on ComposerController {
  // Longer than the autosave bound: a timeout here loses the composer for good.
  static const carryOverReadTimeout = Duration(seconds: 5);

  /// Keeps what the user wrote for another account. Draft, identity and files belong to this account, so they stay.
  /// Inline images held as `data:` URIs upload again when it is sent. A `cid:` one whose download failed is dropped and listed.
  /// A body not loaded yet, or a failed or unanswered editor read, throws, so the composer counts as lost and the leave goes on.
  Future<CarriedOverComposer> carryOverToAnotherAccount() async {
    // An editor still loading or failed to load reads as an empty body, which would count as kept.
    if (isEmailBodyNotReady || isEditedEmailContentLoadFailed) throw const ComposerBodyNotLoadedException();
    autoCreateEmailTag();
    final content = await readContentInEditor().timeout(carryOverReadTimeout);
    final body = _carriedBody(content, uploadController.mapInlineAttachments);
    final openedWith = composerArguments.value;
    // The reopened composer has no former identity, so it would never remove this one's BCC.
    final identityBcc = identitySelected.value?.bcc ?? const {};
    return (
      arguments: ComposerArguments(
        // Both rebuild the composer from these arguments only, without a server read.
        emailActionType: PlatformInfo.isWeb
            ? EmailActionType.reopenComposerBrowser
            : EmailActionType.restoreComposerFromPersistentCache,
        presentationEmail: PresentationEmail(
          subject: subjectEmail.value,
          to: listToEmailAddress.toSet(),
          cc: listCcEmailAddress.toSet(),
          bcc: listBccEmailAddress.where((address) => !identityBcc.contains(address)).toSet(),
          replyTo: listReplyToEmailAddress.toSet(),
        ),
        emailContents: body.content,
        messageId: openedWith?.messageId,
        references: openedWith?.references,
        hasRequestReadReceipt: hasRequestReadReceipt.value,
        isMarkAsImportant: isMarkAsImportant.value,
        displayMode: screenDisplayMode.value,
        savedActionType: EmailActionType.compose,
      ),
      droppedAttachmentNames: [
        ...uploadController.listUploadAttachments.map((file) => file.fileName),
        ...body.droppedImageNames,
      ].where((name) => name.isNotEmpty).toList(),
    );
  }
}

/// Like [HtmlUtils.removeAllSignatures]: the reopened composer has no former identity to remove it, and quoted ones stay.
/// A `cid:` image points at an attachment of this account, which the reopened composer cannot reach.
({String content, List<String> droppedImageNames}) _carriedBody(String content, Map<String, Attachment> inlineAttachments) {
  final fragment = parseFragment(content);
  final signatures = fragment.querySelectorAll('.tmail-signature').where((element) => !_isQuoted(element)).toList();
  final cidImages = fragment.querySelectorAll('img[src^="cid:"]');
  if (signatures.isEmpty && cidImages.isEmpty) return (content: content, droppedImageNames: const []);
  final droppedImageNames = cidImages.map((image) {
    final cid = image.attributes['src']!.substring('cid:'.length).trim();
    return inlineAttachments[cid]?.name ?? cid;
  }).toList();
  for (final element in [...signatures, ...cidImages]) {
    element.remove();
  }
  return (content: fragment.outerHtml, droppedImageNames: droppedImageNames);
}

bool _isQuoted(Element element) {
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (parent.localName == 'blockquote' || parent.localName == 'cite') return true;
  }
  return false;
}
