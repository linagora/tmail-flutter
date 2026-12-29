import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/email_action_type.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/email_action_type_extension.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

void main() {
  group('EmailActionType star titles', () {
    test('name the action that stars the message', () {
      expect(EmailActionType.markAsStarred.getTitle(AppLocalizations()), 'Mark as starred');
    });

    test('name the action that unstars the message', () {
      expect(EmailActionType.unMarkAsStarred.getTitle(AppLocalizations()), 'Unstar');
    });
  });
}
