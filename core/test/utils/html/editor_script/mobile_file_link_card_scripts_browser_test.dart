@TestOn('chrome')
library;

import 'dart:js_interop';

import 'package:core/utils/html/editor_script/mobile_file_link_card_scripts.dart';
import 'package:core/utils/html/file_link_card_html_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

const _image = '<img alt="" width="1" height="1">';

void main() {
  late web.HTMLDivElement editor;

  setUp(() {
    editor = web.HTMLDivElement()
      ..id = 'editor'
      ..contentEditable = 'true';
    web.document.body!.append(editor);
  });

  tearDown(() => editor.remove());

  group('startParagraphAtCaret', () {
    /// Puts the caret (or the selection between two bars) where `|` stands.
    void setContent(String htmlWithCaret) {
      editor.innerHTML = htmlWithCaret.replaceAll('|', '<i class="caret"></i>').toJS;
      editor.focus();
      _runJs('''
        const marks = [...document.querySelectorAll('#editor .caret')];
        const range = document.createRange();
        range.setStartBefore(marks[0]);
        range.setEndAfter(marks[marks.length - 1]);
        getSelection().removeAllRanges();
        getSelection().addRange(range);
        marks.forEach((mark) => mark.remove());
        document.querySelector('#editor').normalize();
      ''');
    }

    String blocksAfterRun() {
      _runJs(MobileFileLinkCardScripts.startParagraphAtCaret);
      return editor.innerHTML.toString();
    }

    final splitCases = {
      'in the middle of the text': ('<p>ab|cd</p>', '<p>ab</p><p>cd</p>'),
      'at the end of the text': ('<p>ab|</p>', '<p>ab</p><p><br></p>'),
      'after an image': ('<p>$_image|</p>', '<p>$_image</p><p><br></p>'),
      'before selected text': ('<p>a|bc|d</p>', '<p>a</p><p>d</p>'),
    };
    splitCases.forEach((name, htmls) {
      test('starts a new paragraph when the caret is $name', () {
        setContent(htmls.$1);

        expect(blocksAfterRun(), htmls.$2);
      });
    });

    final untouchedCases = {
      'at the start of the text': '<p>x</p><p>|ab</p>',
      'on an empty line': '<p>x</p><p>|<br></p>',
    };
    untouchedCases.forEach((name, html) {
      test('adds no blank line when the caret is $name', () {
        setContent(html);

        expect(blocksAfterRun(), html.replaceAll('|', ''));
      });
    });

    test('keeps selected text for the insert to replace', () {
      setContent('<p>|ab|</p>');

      expect(blocksAfterRun(), '<p>ab</p>');
      expect(web.window.getSelection().toString(), 'ab');
    });

    test('does nothing without a selection', () {
      editor.innerHTML = '<p>ab</p>'.toJS;
      web.window.getSelection()!.removeAllRanges();

      expect(blocksAfterRun(), '<p>ab</p>');
    });
  });

  group('lockCardsOnEdit', () {
    final card = FileLinkCardHtmlBuilder.buildFileLinkCard(
      const FileLinkCardContent(
        href: 'https://drive.example.com/file',
        title: 'one.pdf',
        actionLabel: 'Open in drive',
        iconZoneHtml: '',
      ),
    );
    // What WebKit leaves of an inserted card.
    final unlockedCard = card.replaceFirst(' contenteditable="false"', '');

    void dispatch(String type) =>
        editor.dispatchEvent(web.InputEvent(type, web.InputEventInit(bubbles: true)));

    List<String?> locks() {
      final cards = editor.querySelectorAll('a');
      return [
        for (var i = 0; i < cards.length; i++)
          (cards.item(i)! as web.Element).getAttribute('contenteditable'),
      ];
    }

    for (final event in ['beforeinput', 'input']) {
      test('locks every unlocked card on $event', () {
        editor.innerHTML = '<div>$unlockedCard$unlockedCard</div>'.toJS;
        _runJs(MobileFileLinkCardScripts.lockCardsOnEdit);

        dispatch(event);

        expect(locks(), ['false', 'false']);
      });
    }

    test('leaves the body as it was until the user edits', () {
      editor.innerHTML = '<div>$unlockedCard</div>'.toJS;

      _runJs(MobileFileLinkCardScripts.lockCardsOnEdit);

      expect(locks(), [null]);
    });

    test('leaves ordinary links editable', () {
      editor.innerHTML = '<p><a href="https://example.com">link</a></p>'.toJS;
      _runJs(MobileFileLinkCardScripts.lockCardsOnEdit);

      dispatch('input');

      expect(locks(), [null]);
    });
  });
}

/// `eval` hands script errors over to the test, an injected script tag hides them.
@JS('eval')
external void _runJs(String source);
