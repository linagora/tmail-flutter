import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

typedef StarToastCase = ({String locale, int count, String starred, String unstarred});

void main() {
  const cases = <StarToastCase>[
    (locale: 'en', count: 1, starred: 'Starred 1 message', unstarred: 'Unstarred 1 message'),
    (locale: 'en', count: 2, starred: 'Starred 2 messages', unstarred: 'Unstarred 2 messages'),
    (locale: 'fr', count: 1, starred: '1 message marqué comme favori', unstarred: '1 message retiré des favoris'),
    (locale: 'fr', count: 3, starred: '3 messages marqués comme favoris', unstarred: '3 messages retirés des favoris'),
    (locale: 'ru', count: 1, starred: '1 сообщение добавлено в избранное', unstarred: '1 сообщение удалено из избранного'),
    (locale: 'ru', count: 21, starred: '21 сообщение добавлено в избранное', unstarred: '21 сообщение удалено из избранного'),
    (locale: 'ru', count: 5, starred: 'Добавлено в избранное сообщений: 5', unstarred: 'Удалено из избранного сообщений: 5'),
    (locale: 'uk', count: 21, starred: '21 повідомлення позначено зірочкою', unstarred: 'Зірочку знято з 21 повідомлення'),
    (locale: 'uk', count: 5, starred: 'Позначено зірочкою повідомлень: 5', unstarred: 'Зірочку знято з повідомлень: 5'),
    (locale: 'mn', count: 1, starred: '1 мессежийг одтой гэж тэмдэглэв', unstarred: '1 мессежийн одыг арилгав'),
    (locale: 'mn', count: 2, starred: '2 мессежийг одтой гэж тэмдэглэв', unstarred: '2 мессежийн одыг арилгав'),
    (locale: 'vi', count: 1, starred: 'Đã gắn sao 1 email', unstarred: 'Đã gỡ sao 1 email'),
    (locale: 'vi', count: 4, starred: 'Đã gắn sao 4 email', unstarred: 'Đã gỡ sao 4 email'),
  ];

  setUpAll(() {
    final previousDefaultLocale = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = previousDefaultLocale);
  });

  group('AppLocalizations star toast test:', () {
    for (final toastCase in cases) {
      test('should pluralize the star toasts in ${toastCase.locale} for ${toastCase.count} messages', () async {
        final appLocalizations = await AppLocalizations.load(Locale(toastCase.locale));

        expect(appLocalizations.marked_star_multiple_item(toastCase.count), toastCase.starred);
        expect(appLocalizations.marked_unstar_multiple_item(toastCase.count), toastCase.unstarred);
      });
    }
  });
}
