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
  (
    description: 'forwarding explanation',
    locale: 'en',
    message: (l) => l.forwardingSettingExplanation,
    expected: 'Email addresses listed below will receive your emails.',
  ),
  (
    description: 'recipients added toast',
    locale: 'en',
    message: (l) => l.toastMessageAddRecipientsSuccessfully,
    expected: 'Added to the recipient list.',
  ),
  (
    description: 'recipients added toast',
    locale: 'fr',
    message: (l) => l.toastMessageAddRecipientsSuccessfully,
    expected: 'Les adresses e-mails ont été ajoutées à la liste des destinataires.',
  ),
  (
    description: 'count of 0 recipients',
    locale: 'en',
    message: (l) => l.numberOfRecipients(0),
    expected: '0 recipients',
  ),
  (
    description: 'count of 1 recipient',
    locale: 'en',
    message: (l) => l.numberOfRecipients(1),
    expected: '1 recipient',
  ),
  (
    description: 'count of 2 recipients',
    locale: 'en',
    message: (l) => l.numberOfRecipients(2),
    expected: '2 recipients',
  ),
  (
    description: 'count of 0 recipients',
    locale: 'fr',
    message: (l) => l.numberOfRecipients(0),
    expected: '0 destinataire',
  ),
  (
    description: 'count of 1 recipient',
    locale: 'fr',
    message: (l) => l.numberOfRecipients(1),
    expected: '1 destinataire',
  ),
  (
    description: 'count of 2 recipients',
    locale: 'fr',
    message: (l) => l.numberOfRecipients(2),
    expected: '2 destinataires',
  ),
  (
    description: 'count of 2 recipients',
    locale: 'ru',
    message: (l) => l.numberOfRecipients(2),
    expected: '2 получатель',
  ),
  (
    description: 'count of 2 recipients',
    locale: 'it',
    message: (l) => l.numberOfRecipients(2),
    expected: '2 destinatario',
  ),
  (
    description: 'empty Starred title',
    locale: 'en',
    message: (l) => l.youDoNotHaveAnyFavoritesEmails,
    expected: 'You don’t have any starred emails.',
  ),
  (
    description: 'empty Starred hint',
    locale: 'en',
    message: (l) => l.startToAddFavoritesEmails,
    expected: 'Star emails to find them here.',
  ),
  (
    description: 'one year search filter',
    locale: 'en',
    message: (l) => l.lastYears,
    expected: 'Last year',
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
