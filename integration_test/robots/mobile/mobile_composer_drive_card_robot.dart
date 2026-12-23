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
  Future<void> setBodyWithCaret(String text, int offset) async {
    await _evaluate('''
      (() => {
        const editor = document.querySelector('#editor');
        const paragraph = document.createElement('p');
        paragraph.textContent = '$text';
        editor.replaceChildren(paragraph);
        editor.focus();
        window.getSelection().collapse(paragraph.firstChild, $offset);
      })();''');
    // What the attach button does before the picker takes the focus.
    await _controller.htmlEditorApi?.storeSelectionRange();
  }

  /// The Drive picker is a remote page, so the pick is handed over as the picker does.
  Future<void> pickFromDrive(List<String> fileNames) =>
      _controller.handleDrivePickResult([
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

  /// Expects the body text, where every whole and locked card reads `[file name]`.
  Future<void> expectBody(String expected) async {
    final body = await _evaluate('''
      (() => {
        const copy = document.querySelector('#editor').cloneNode(true);
        copy.querySelectorAll('a.tmail-file-link-card').forEach((card) => {
          const title = card.querySelector('[title]')?.title;
          const isWhole = title && card.querySelector('img') && card.textContent.includes('↗');
          const isLocked = card.getAttribute('contenteditable') === 'false';
          card.replaceWith(isWhole && isLocked ? '[' + title + ']' : '[broken card]');
        });
        return copy.textContent;
      })();''');
    expect(body, expected);
  }

  Future<dynamic> _evaluate(String source) async =>
      _controller.htmlEditorApi?.webViewController.evaluateJavascript(source: source);

  ComposerController get _controller =>
      _findComposerController() ?? (throw StateError('No composer controller'));
}
