import 'dart:io';
import 'dart:typed_data';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:model/upload/file_info.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:rich_text_composer/rich_text_composer.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/popup_item_widget.dart';
import 'package:tmail_ui_user/features/composer/domain/state/download_image_as_base64_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view.dart';
import 'package:tmail_ui_user/features/composer/presentation/view/mobile/mobile_editor_view.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/attachment_item_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/list_recipients_collapsed_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/app_bar_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/from_composer_mobile_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_suggestion_item_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/subject_composer_widget.dart';
import 'package:tmail_ui_user/features/upload/domain/state/local_image_picker_state.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

import '../base/core_robot.dart';
import '../extensions/patrol_file_extensions.dart';
import '../extensions/patrol_finder_extension.dart';
import '../utils/blob_file_info.dart';
import '../utils/recipient_suggestion_diagnostics.dart';
import '../utils/wait_for_condition.dart';
import '../utils/xhr_blob_send_recorder.dart';

class ComposerRobot extends CoreRobot {
  ComposerRobot(super.$);

  Future<void> expandRecipientsFields() async {
    await $(RecipientsCollapsedComposerWidget).$(GestureDetector).tap();
  }

  Future<void> addRecipientIntoField({
    required PrefixEmailAddress prefixEmailAddress,
    required String email,
  }) async {
    final finder = $(RecipientComposerWidget).which<RecipientComposerWidget>(
        (widget) => widget.prefix == prefixEmailAddress);
    await finder.enterTextWithoutTapAction(email);

    final suggestion = $(RecipientSuggestionItemWidget)
        .which<RecipientSuggestionItemWidget>(
            (widget) => widget.emailAddress.email?.contains(email) ?? false);
    try {
      await suggestion.tap();
    } catch (_) {
      try {
        await printRecipientSuggestionDiag($, finder, email);
      } catch (_) {
        // The diagnostic must never hide the test failure.
      }
      rethrow;
    }
  }

  Future<void> addSubject(String subject) async {
    final finder = $(SubjectComposerWidget);
    final isTextFieldFocused = finder
        .which<SubjectComposerWidget>(
            (view) => view.focusNode?.hasFocus ?? false)
        .exists;
    if (!isTextFieldFocused) {
      await finder.tap();
    }
    await $.pumpAndTrySettle();
    await finder.enterTextWithoutTapAction(subject);
  }

  Future<void> addContent(String content) async {
    ComposerController? composerController;
    await $(ComposerView)
        .which<ComposerView>((widget) {
          composerController = widget.controller;
          return true;
        })
        .$(MobileEditorView)
        .$(HtmlEditor)
        .$(InAppWebView)
        .tap();

    await composerController?.htmlEditorApi?.requestFocusLastChild();

    await composerController?.htmlEditorApi?.insertHtml('$content <br><br>');
  }

  Future<void> waitForBodyContaining(String text) {
    return waitForCondition(
      () async {
        final body = await findComposerController()?.htmlEditorApi?.getText();
        return body?.contains(text) ?? false;
      },
      reason: 'typed body to reach the composer',
    );
  }

  Future<void> sendEmail(ImagePaths imagePaths) async {
    await $(const ValueKey(UiKeys.sendEmailButton)).tap();
  }

  Future<void> grantContactPermission({
    Duration? timeout,
  }) async {
    if (await native.isPermissionDialogVisible(
        timeout: timeout ?? const Duration(seconds: 5))) {
      await native.grantPermissionWhenInUse();
    }
  }

  Future<void> tapCloseComposer([ImagePaths? imagePaths]) async {
    await $(const ValueKey(UiKeys.closeComposerButton)).tap();
  }

  Future<void> tapSaveButtonOnSaveDraftConfirmDialog(
      AppLocalizations appLocalizations) async {
    await $(find.text(appLocalizations.save)).tap();
  }

  Future<void> tapMoreOptionOnAppBar() async {
    await $(#composer_more_button).tap();
  }

  Future<void> tapMarkAsImportantPopupItemOnMenu() async {
    await $(#mark_as_important_popup_item).tap();
  }

  Future<void> tapReadReceiptPopupItemOnMenu() async {
    await $(#read_receipt_popup_item).tap();
  }

  Future<void> tapSaveAsDraftPopupItemOnMenu() async {
    await $(#save_as_draft_popup_item).tap();
  }

  Future<void> tapToRecipientExpandButton() async {
    await $(#prefix_to_recipient_expand_button).tap();
  }

  Future<void> tapCcRecipientExpandButton() async {
    await $(#prefix_cc_recipient_expand_button).tap();
  }

  Future<void> tapFromFieldPopupMenu() async {
    await $(FromComposerMobileWidget).$(InkWell).tap();
  }

  Future<void> saveAsTemplate() async {
    await $(AppBarComposerWidget)
        .$(TMailButtonWidget)
        .which<TMailButtonWidget>(
            (widget) => widget.icon == ImagePaths().icMore)
        .tap();
    await $(AppLocalizations().saveAsTemplate).tap();
  }

  ComposerController? findComposerController() => getBinding<ComposerController>();

  Future<void> addAttachment(File file) async {
    final controller = findComposerController()!;
    final fileInfo = await file.toFileInfo();
    _uploadAttachment(controller, fileInfo);
  }

  Future<void> addAttachmentFromBytes(Uint8List bytes, String fileName) async {
    final controller = findComposerController()!;
    final fileInfo = FileBytesInfo(bytes: bytes, fileName: fileName);
    _uploadAttachment(controller, fileInfo);
  }

  Future<void> addAttachmentFromBlob(Uint8List bytes, String fileName, String mimeType) async {
    recordXhrBlobSends();
    final controller = findComposerController()!;
    _uploadAttachment(controller, createBlobFileInfo(bytes, fileName, mimeType));
  }

  Future<void> waitForAttachmentsUploaded() => waitForCondition(() =>
      findComposerController()?.uploadController.attachmentsUploaded.isNotEmpty ?? false);

  Future<void> expectSingleUploadedAttachment({
    required String fileName,
    required int size,
  }) async {
    final uploaded = findComposerController()!.uploadController.attachmentsUploaded.single;
    expect(uploaded.name, fileName);
    expect(uploaded.size?.value, size);
    await $(AttachmentItemComposerWidget)
      .which<AttachmentItemComposerWidget>((widget) => widget.fileName == fileName)
      .waitUntilVisible();
  }

  Future<void> expectUploadSentAsBlob(int size) async {
    expect(recordedXhrBlobSendSizes, [size]);
  }

  void _uploadAttachment(ComposerController controller, FileInfo fileInfo) {
    controller.uploadController.justUploadAttachmentsAction(
      uploadFiles: [fileInfo],
      uploadUri: controller.mailboxDashBoardController.sessionCurrent!.getUploadUri(
        controller.mailboxDashBoardController.accountId.value!,
        jmapUrl: controller.dynamicUrlInterceptors.jmapUrl,
      ),
    );
  }

  Future<void> addInline(File file) async {
    final controller = findComposerController()!;
    final fileInfo = await file.toFileInfo();
    await _addInlineFromFileInfo(controller, fileInfo);
  }

  Future<void> addInlineFromBytes(Uint8List bytes, String fileName) async {
    final controller = findComposerController()!;
    final fileInfo = FileBytesInfo(bytes: bytes, fileName: fileName, isInline: true);
    await _addInlineFromFileInfo(controller, fileInfo);
  }

  Future<void> _addInlineFromFileInfo(ComposerController controller, FileInfo fileInfo) async {
    controller.handleSuccessViewState(LocalImagePickerSuccess(fileInfo));
    await controller.viewState.stream.firstWhere((state) => state.fold(
      (failure) => false,
      (success) => success is DownloadImageAsBase64Success,
    ));
  }

  Future<void> toggleReadReceipt() async {
    await $(PopupItemWidget)
      .which<PopupItemWidget>((widget) => widget.iconAction == ImagePaths().icReadReceipt)
      .tap();
  }

  Future<void> addInlineImageFromFile(File file) async {
    final controller = getBinding<ComposerController>();
    final fileInfo = await file.toFileInfo();

    controller?.handleSuccessViewState(LocalImagePickerSuccess(fileInfo));
  }

  Future<void> tapDiscardChanges() async {
    await $(AppLocalizations().discardChanges).tap();
  }

  Future<void> tapSaveAsDraftButton() async {
    await $(const Key(UiKeys.composerMoreButton)).tap();
    await $.pumpAndSettle();
    await $(const Key(UiKeys.saveDraftPopupItem)).tap();
    await $.pumpAndSettle();
  }

  Future<void> tapSaveAsTemplateButton() async {
    await $(const Key(UiKeys.composerMoreButton)).tap();
    await $.pumpAndSettle();
    await $(const Key(UiKeys.saveTemplatePopupItem)).tap();
    await $.pumpAndSettle();
  }
}
