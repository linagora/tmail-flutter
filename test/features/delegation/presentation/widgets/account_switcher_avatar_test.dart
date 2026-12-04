import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/account_switcher_avatar.dart';

void main() {
  testWidgets('sizes the avatar and initials to the given diameter',
      (tester) async {
    const size = 40.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: accountSwitcherAvatar('bob@example.com', size),
        ),
      ),
    );

    expect(find.text('B'), findsOneWidget);

    final avatarFinder =
        find.ancestor(of: find.text('B'), matching: find.byType(Container)).first;
    expect(tester.getSize(avatarFinder), const Size(size, size));

    final initials = tester.widget<Text>(find.text('B'));
    expect(initials.style?.fontSize, size * 0.44);
  });

  group('avatarInitial', () {
    test('takes the first letter of the contact name when there is one', () {
      expect(avatarInitial('bob@example.com', 'alex Morgan'), 'A');
    });

    test('takes the first letter of the address without a name', () {
      expect(avatarInitial('bob@example.com', null), 'B');
    });

    test('takes the first letter of the address when the name is blank', () {
      expect(avatarInitial('bob@example.com', '  '), 'B');
    });

    test('keeps a combining accent on the first letter of the name', () {
      expect(avatarInitial('bob@example.com', 'e\u0301lodie'), 'E\u0301');
    });

    test('takes the first letter of the address when the name has no letter', () {
      expect(avatarInitial('bob@example.com', '\u{1F600}'), 'B');
      expect(avatarInitial('bob@example.com', '123'), 'B');
    });
  });

  group('avatarSourceText', () {
    test('gives the trimmed name when there is one', () {
      expect(avatarSourceText('bob@example.com', '  Alex Morgan '), 'Alex Morgan');
    });

    test('gives the address without a name', () {
      expect(avatarSourceText('bob@example.com', null), 'bob@example.com');
    });

    test('gives the address when the name is blank', () {
      expect(avatarSourceText('bob@example.com', '  '), 'bob@example.com');
    });
  });

  group('avatarLetterInitials', () {
    test('gives the initials of the contact name', () {
      expect(avatarLetterInitials('bob@example.com', 'Alex Morgan'), 'AM');
    });

    test('gives the address initials without a name', () {
      expect(avatarLetterInitials('bob@example.com', null), 'BO');
    });

    test('falls back to the address initials when the name has no letter', () {
      expect(avatarLetterInitials('bob@example.com', '\u{1F600} \u{1F680}'), 'BO');
    });

    test('falls back to the address initials when the name is digits only', () {
      expect(avatarLetterInitials('bob@example.com', '123'), 'BO');
    });
  });

  testWidgets('shows the initial of the contact name', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: accountSwitcherAvatar('bob@example.com', 40, name: 'Alex Morgan'))),
    );

    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsNothing);
  });
}
