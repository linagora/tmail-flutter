import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/prefix_recipient_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/composer_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/from_composer_mobile_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/attachment_composer_widget.dart';
import 'package:tmail_ui_user/features/upload/domain/model/upload_task_id.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/upload_file_state.dart';

Widget recipientRows({required int to, required int cc}) => Column(children: [
  FromComposerMobileWidget(
    imagePaths: Get.find(), responsiveUtils: Get.find(),
    margin: ComposerStyle.mobileRecipientMargin, padding: ComposerStyle.mobileRecipientPadding,
  ),
  _recipient(PrefixEmailAddress.to, to),
  _recipient(PrefixEmailAddress.cc, cc),
  _recipient(PrefixEmailAddress.bcc, 0),
  _recipient(PrefixEmailAddress.replyTo, 0),
]);

Widget _recipient(PrefixEmailAddress prefix, int count) => RecipientComposerWidget(
  prefix: prefix,
  isTestingForWeb: true,
  fromState: PrefixRecipientState.enabled,
  toState: PrefixRecipientState.enabled,
  ccState: PrefixRecipientState.enabled,
  bccState: PrefixRecipientState.enabled,
  replyToState: PrefixRecipientState.enabled,
  listEmailAddress: List.generate(count, (i) => EmailAddress(null, 'recipient$i@example.com')),
  imagePaths: Get.find(),
  maxWidth: 402,
  margin: ComposerStyle.mobileRecipientMargin,
  padding: ComposerStyle.mobileRecipientPadding,
);

// The collapsed list is over the size limit, so its header is at its tallest.
Widget attachmentList({required bool isCollapsed}) => AttachmentComposerWidget(
  listFileUploaded: List.generate(10, (i) => UploadFileState(
    UploadTaskId('$i'),
    attachment: Attachment(size: UnsignedInt(isCollapsed ? 2 * 1024 * 1024 : 0)),
  )),
  isCollapsed: isCollapsed, onDeleteAttachmentAction: (_) {}, onToggleExpandAttachmentAction: (_) {},
  onPreviewAttachmentAction: (_) {},
);
