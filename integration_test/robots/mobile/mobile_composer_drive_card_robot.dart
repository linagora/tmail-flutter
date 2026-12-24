import 'dart:convert';

import 'package:core/utils/platform_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:workplace/domain/entity/drive_document.dart';

import '../../base/core_robot.dart';
import '../composer_team_sender_robot.dart';

/// Inserts Drive link cards in the mobile editor and reads back what is left of them.
class MobileComposerDriveCardRobot extends CoreRobot {
  final ComposerControllerFinder _findComposerController;

  MobileComposerDriveCardRobot(super.$, this._findComposerController);

  /// Replaces the body with one paragraph and puts the caret at [offset] in it.
  Future<void> setBodyWithCaret(String text, int offset) => _evaluate('''
      (() => {
        const editor = document.querySelector('#editor');
        const paragraph = document.createElement('p');
        paragraph.textContent = ${jsonEncode(text)};
        editor.replaceChildren(paragraph);
        editor.focus();
        window.getSelection().collapse(paragraph.firstChild, $offset);
      })();''');

  /// The Drive picker is a remote page, so the pick is handed over as the picker does.
  Future<void> pickFromDrive(List<String> fileNames) async {
    // What the attach button does before the picker takes the focus.
    await _controller.htmlEditorApi?.storeSelectionRange();
    await _controller.handleDrivePickResult([
      for (final name in fileNames)
        DriveDocument(
          id: name,
          name: name,
          size: 1,
          sharingLink: Uri.parse('https://drive.example.com/$name'),
          // WebKit only cuts a card that shows a thumbnail.
          thumbnail: DriveDocumentThumbnail(
            link: Uri.parse('https://drive.example.com/$name.png'),
          ),
        ),
    ]);
  }

  /// Expects the text of each block, where every whole and locked card reads
  /// `[file name]` and a blank line reads as an empty text. Android may keep a card
  /// in the line of the text, so only iOS compares the blocks one by one.
  Future<void> expectBody(List<String> expectedBlocks) async {
    final blocks = await _evaluate('''
      (() => {
        const copy = document.querySelector('#editor').cloneNode(true);
        copy.querySelectorAll('a.tmail-file-link-card').forEach((card) => {
          const title = card.querySelector('[title]')?.title;
          const isWhole = title && card.querySelector('img') && card.textContent.includes('↗');
          const isLocked = card.getAttribute('contenteditable') === 'false';
          card.replaceWith(isWhole && isLocked ? '[' + title + ']' : '[broken card]');
        });
        return [...copy.childNodes].map((block) => block.textContent);
      })();''');
    if (PlatformInfo.isIOS) {
      expect(blocks, expectedBlocks);
    } else {
      expect((blocks as List).join(), expectedBlocks.join());
    }
  }

  Future<dynamic> _evaluate(String source) async =>
      _controller.htmlEditorApi?.webViewController.evaluateJavascript(source: source);

  ComposerController get _controller =>
      _findComposerController() ?? (throw StateError('No composer controller'));
}
