/// Scripts keeping file link cards whole in the mobile composer editor.
abstract final class MobileFileLinkCardScripts {
  /// Run right before `insertHTML`. WebKit merges the first inserted block into
  /// the text before the caret, which cuts a card in two, so the caret first
  /// moves to a paragraph of its own. The engine itself tells whether anything
  /// precedes the caret, so text, spaces and images all count.
  static const startParagraphAtCaret = '''
      (() => {
        const selection = window.getSelection();
        if (!selection || selection.rangeCount === 0) return;

        const range = selection.getRangeAt(0).cloneRange();
        selection.collapseToStart();
        selection.modify('extend', 'backward', 'paragraphboundary');
        const isAtParagraphStart = selection.isCollapsed;
        selection.removeAllRanges();
        selection.addRange(range);

        if (!isAtParagraphStart) document.execCommand('insertParagraph');
      })();''';

  /// WebKit drops `contenteditable="false"` from inserted HTML, which lets the
  /// user type inside a card and lets Backspace cut it in two. The lock goes back
  /// after every edit, and before it for cards of drafts saved without the lock.
  /// Not on load: an untouched draft must keep the body it was saved with.
  static const lockCardsOnEdit = '''
      (() => {
        const root = document.querySelector('#editor');
        if (!root || root.dataset.fileLinkCardLockAttached) return;
        root.dataset.fileLinkCardLockAttached = 'true';

        const unlockedCards = 'a.tmail-file-link-card:not([contenteditable="false"])';
        const lockCards = () => root.querySelectorAll(unlockedCards)
          .forEach((card) => card.setAttribute('contenteditable', 'false'));

        root.addEventListener('beforeinput', lockCards, true);
        root.addEventListener('input', lockCards, true);
      })();''';
}
