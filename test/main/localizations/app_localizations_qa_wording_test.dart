import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

typedef WordingCase = ({
  String description,
  String locale,
  String Function(AppLocalizations) message,
  String expected,
});

String _deleteDialog(AppLocalizations localizations, int count) =>
    localizations.delete_multiple_messages_dialog(count, 'Trash');

final _cases = <WordingCase>[
  (
    description: 'delete dialog for 0 items',
    locale: 'en',
    message: (l) => _deleteDialog(l, 0),
    expected: 'You are about to permanently delete 0 items in Trash. Do you want to continue?',
  ),
  (
    description: 'delete dialog for 0 items',
    locale: 'fr',
    message: (l) => _deleteDialog(l, 0),
    expected: 'Vous allez supprimer définitivement 0 élément dans Trash. Voulez-vous continuer ?',
  ),
  (
    description: 'delete dialog for 1 item',
    locale: 'en',
    message: (l) => _deleteDialog(l, 1),
    expected: 'You are about to permanently delete 1 item in Trash. Do you want to continue?',
  ),
  (
    description: 'delete dialog for 2 items',
    locale: 'en',
    message: (l) => _deleteDialog(l, 2),
    expected: 'You are about to permanently delete 2 items in Trash. Do you want to continue?',
  ),
  (
    description: 'delete dialog for 1 item',
    locale: 'fr',
    message: (l) => _deleteDialog(l, 1),
    expected: 'Vous allez supprimer définitivement 1 élément dans Trash. Voulez-vous continuer ?',
  ),
  (
    description: 'delete dialog for 2 items',
    locale: 'fr',
    message: (l) => _deleteDialog(l, 2),
    expected: 'Vous allez supprimer définitivement 2 éléments dans Trash. Voulez-vous continuer ?',
  ),
  (
    description: 'delete dialog for 1 item',
    locale: 'ja',
    message: (l) => _deleteDialog(l, 1),
    expected: 'Trash 内の 1 件のアイテムを完全に削除します。続行しますか？',
  ),
  (
    description: 'team mailbox section header',
    locale: 'fr',
    message: (l) => l.teamMailBoxes,
    expected: 'Boîtes d\'équipe',
  ),
  (
    description: 'rule count header',
    locale: 'en',
    message: (l) => l.headerNameOfRules,
    expected: 'Number of rules:',
  ),
  (
    description: 'rule count header',
    locale: 'fr',
    message: (l) => l.headerNameOfRules,
    expected: 'Nombre de règles :',
  ),
  (
    description: 'rule created toast',
    locale: 'en',
    message: (l) => l.newFilterWasCreated,
    expected: 'New rule was created',
  ),
  (
    description: 'rule created toast',
    locale: 'fr',
    message: (l) => l.newFilterWasCreated,
    expected: 'Une nouvelle règle a été créée',
  ),
  (
    description: 'rule updated toast',
    locale: 'en',
    message: (l) => l.yourFilterHasBeenUpdated,
    expected: 'Your rule has been updated',
  ),
  (
    description: 'rule updated toast',
    locale: 'fr',
    message: (l) => l.yourFilterHasBeenUpdated,
    expected: 'Votre règle a été mise à jour',
  ),
  (
    description: 'German star action label',
    locale: 'de',
    message: (l) => l.mark_as_starred,
    expected: 'Mit Stern markieren',
  ),
];

void main() {
  setUpAll(() {
    final previousDefaultLocale = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = previousDefaultLocale);
  });

  group('AppLocalizations QA wording test:', () {
    for (final wording in _cases) {
      test('should word the ${wording.description} in ${wording.locale}', () async {
        final localizations = await AppLocalizations.load(Locale(wording.locale));

        expect(wording.message(localizations), wording.expected);
      });
    }
  });
}
