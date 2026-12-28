import 'dart:io';
import 'dart:typed_data';

import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import 'abstract_composer_code_view_robot.dart';
import 'abstract_composer_editor_keyboard_robot.dart';
import 'abstract_composer_editor_link_assertion_robot.dart';
import 'abstract_composer_recipient_robot.dart';
import 'abstract_composer_reload_robot.dart';
import 'abstract_composer_restricted_distribution_robot.dart';
import 'abstract_composer_signature_robot.dart';
import 'abstract_composer_send_on_behalf_robot.dart';
import 'abstract_composer_team_sender_robot.dart';

abstract class AbstractComposerRobot {
  AbstractComposerRecipientRobot get recipient;

  AbstractComposerTeamSenderRobot get teamSender;
  AbstractComposerRestrictedDistributionRobot get restrictedDistribution;

  AbstractComposerSendOnBehalfRobot get sendOnBehalf;

  AbstractComposerReloadRobot? get reload;

  /// Web only: real key presses in the Summernote editor.
  AbstractComposerEditorKeyboardRobot? get editorKeyboard;

  /// Web only: the "Embed code" HTML source view.
  AbstractComposerCodeViewRobot? get codeView;

  /// Web only: identity signature checks in the editor iframe.
  AbstractComposerSignatureRobot? get signature;

  /// Web only: link checks in the editor iframe.
  AbstractComposerEditorLinkAssertionRobot? get editorLinks;

  Future<void> expectComposerViewVisible();
  /// Lets pending frames settle, then checks no composer is open.
  Future<void> expectComposerViewAbsent();
  /// Discards the draft if closing asks to keep it.
  Future<void> expectComposerClosedDiscardingChanges();
  /// Taps close on an unmodified composer and expects it to close without
  /// asking whether to save the draft.
  Future<void> expectComposerClosedWithoutSavePrompt();
  Future<void> grantContactPermission({Duration? timeout});
  Future<void> addRecipient(PrefixEmailAddress prefix, String email);
  Future<void> addSubject(String subject);
  Future<void> addContent(String content);
  /// Waits until the composer's editor body contains [text], so a send right
  /// after typing does not race the editor sync.
  Future<void> waitForBodyContaining(String text);
  Future<void> send();
  Future<void> focusEditorAboveReplyBody();
  Future<void> addInlineAtCursorPosition(File file);
  Future<void> waitForSignatureToLoad();
  Future<void> tapCloseComposer();
  Future<void> tapSaveButtonOnSaveDraftConfirmDialog(AppLocalizations appLocalizations);
  // Use bytes instead of File so these methods work on web (no dart:io / path_provider).
  Future<void> addAttachmentFromBytes(Uint8List bytes, String fileName);
  Future<void> addInlineFromBytes(Uint8List bytes, String fileName);
  // Web only: uploads through a real `blob:` URL (FileBlobInfo).
  Future<void> addAttachmentFromBlob(Uint8List bytes, String fileName, String mimeType);
  Future<void> waitForAttachmentsUploaded();
  // Size is server-computed, so it proves the bytes actually reached the server.
  Future<void> expectSingleUploadedAttachment({required String fileName, required int size});
  // Web only: the XHR body must be the Blob itself, never Dart-read bytes.
  Future<void> expectUploadSentAsBlob(int size);
  Future<void> tapSaveAsDraftButton();
  Future<void> tapSaveAsTemplateButton();
  Future<void> tapDiscardChanges();
  /// Returns the active [ComposerController] for the currently visible composer.
  /// Platform implementations must resolve the correct GetX tag (web uses a
  /// per-instance composerId tag; mobile uses the default null tag).
  ComposerController? findComposerController();
  // Cmd+K on macOS, Ctrl+K elsewhere — mirrors the JS isMac heuristic in the editor.
  Future<void> openInsertLinkDialogViaKeyboardShortcut();
  Future<void> expectInsertLinkDialogVisible(AppLocalizations appLocalizations);
}
