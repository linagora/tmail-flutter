import 'package:core/presentation/views/shortcut/key_shortcut.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/shortcut/mail/mail_view_action_shortcut_type.dart';
import 'package:tmail_ui_user/features/thread_detail/presentation/extension/key_shortcut_extension.dart';

void main() {
  group('KeyShortcutExtension.mailViewActionShortcutType', () {
    test('SHOULD return closeThreadDetail WHEN Escape is forwarded from the iframe', () {
      final shortcut = KeyShortcut(key: 'Escape', code: 'Escape');

      expect(
        shortcut.mailViewActionShortcutType,
        MailViewActionShortcutType.closeThreadDetail,
      );
    });

    test('SHOULD return null WHEN Shift+Escape is forwarded from the iframe', () {
      final shortcut = KeyShortcut(key: 'Escape', code: 'Escape', shift: true);

      expect(shortcut.mailViewActionShortcutType, isNull);
    });

    test('SHOULD keep the existing mail view mappings', () {
      final expected = {
        KeyShortcut(key: 'r', code: 'KeyR'): MailViewActionShortcutType.reply,
        KeyShortcut(key: 'R', code: 'KeyR', shift: true): MailViewActionShortcutType.replyAll,
        KeyShortcut(key: 'f', code: 'KeyF'): MailViewActionShortcutType.forward,
        KeyShortcut(key: 'u', code: 'KeyU'): MailViewActionShortcutType.markAsUnread,
        KeyShortcut(key: 'n', code: 'KeyN'): MailViewActionShortcutType.newMessage,
        KeyShortcut(key: 'Backspace', code: 'Backspace'): MailViewActionShortcutType.delete,
        KeyShortcut(key: 'Delete', code: 'Delete'): MailViewActionShortcutType.delete,
      };

      expected.forEach((shortcut, type) {
        expect(shortcut.mailViewActionShortcutType, type, reason: shortcut.key);
      });
    });

    test('SHOULD return null WHEN the key is not a mail view shortcut', () {
      final shortcut = KeyShortcut(key: 'x', code: 'KeyX');

      expect(shortcut.mailViewActionShortcutType, isNull);
    });
  });
}
