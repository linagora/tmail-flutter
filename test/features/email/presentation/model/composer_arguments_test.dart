import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_persistent_cache.dart';

void main() {
  // An own-identity draft carries no Sender header either, so the email alone cannot tell the choice.
  final noSender = Email(subject: 'subject');

  group('ComposerArguments.fromSessionStorageBrowser:', () {
    ComposerArguments reloadedFrom(ComposerCache cache) =>
        ComposerArguments.fromSessionStorageBrowser(ComposerCache.fromJson(cache.toJson()));

    test('SHOULD send anonymously WHEN the stored composer was sending anonymously', () {
      final arguments = reloadedFrom(ComposerCache(email: noSender, isSendingAnonymously: true));

      expect(arguments.isSendingAnonymously, isTrue);
    });

    test('SHOULD NOT send anonymously WHEN the stored composer used an own identity', () {
      final arguments = reloadedFrom(ComposerCache(email: noSender, isSendingAnonymously: false));

      expect(arguments.isSendingAnonymously, isFalse);
    });

    test('SHOULD leave the anonymity unset WHEN a cache from an older version has no choice stored', () {
      final arguments = ComposerArguments.fromSessionStorageBrowser(
        ComposerCache.fromJson(ComposerCache(email: noSender).toJson()..remove('isSendingAnonymously')),
      );

      expect(arguments.isSendingAnonymously, isNull);
    });
  });

  group('ComposerArguments.fromComposerPersistentCache:', () {
    ComposerArguments restoredFrom(ComposerPersistentCache cache) =>
        ComposerArguments.fromComposerPersistentCache(ComposerPersistentCache.fromJson(cache.toJson()));

    test('SHOULD send anonymously WHEN the stored composer was sending anonymously', () {
      final arguments = restoredFrom(ComposerPersistentCache(email: noSender, isSendingAnonymously: true));

      expect(arguments.isSendingAnonymously, isTrue);
    });

    test('SHOULD NOT send anonymously WHEN the stored composer used an own identity', () {
      final arguments = restoredFrom(ComposerPersistentCache(email: noSender, isSendingAnonymously: false));

      expect(arguments.isSendingAnonymously, isFalse);
    });
  });
}
