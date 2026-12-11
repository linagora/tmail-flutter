import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_loaded_cache.dart';

import '../../../../fixtures/delegation_fixtures.dart';

EmailId emailIdOf(int index) => EmailId(Id('$index'));

Email emailOf(int index, {String? preview}) =>
    Email(id: emailIdOf(index), preview: preview ?? 'body $index');

void main() {
  final bob = DelegationFixtures.bobAccountId;
  final carol = DelegationFixtures.carolAccountId;
  late EmailLoadedCache cache;

  setUp(() => cache = EmailLoadedCache());

  group('EmailLoadedCache', () {
    test('returns the body put for the same account and email', () {
      cache.put(bob, emailIdOf(1), emailOf(1));

      expect(cache.get(bob, emailIdOf(1)), emailOf(1));
    });

    test('returns null for an email never put', () {
      cache.put(bob, emailIdOf(1), emailOf(1));

      expect(cache.get(bob, emailIdOf(2)), isNull);
    });

    test('SHOULD NOT return the body of another account', () {
      cache.put(bob, emailIdOf(1), emailOf(1));

      expect(cache.get(carol, emailIdOf(1)), isNull);
    });

    test('SHOULD NOT drop the bodies of the shown account when another account reads', () {
      cache.put(bob, emailIdOf(1), emailOf(1));

      expect(cache.get(carol, emailIdOf(1)), isNull);

      expect(cache.get(bob, emailIdOf(1)), emailOf(1));
    });

    test('drops the bodies of the previous account when another account puts one', () {
      cache.put(bob, emailIdOf(1), emailOf(1));
      cache.put(carol, emailIdOf(2), emailOf(2));

      expect(cache.get(bob, emailIdOf(1)), isNull);
      expect(cache.get(carol, emailIdOf(2)), emailOf(2));
    });

    test('evicts the oldest body once the limit is reached', () {
      for (var i = 0; i <= EmailLoadedCache.limit; i++) {
        cache.put(bob, emailIdOf(i), emailOf(i));
      }

      expect(cache.get(bob, emailIdOf(0)), isNull);
      for (var i = 1; i <= EmailLoadedCache.limit; i++) {
        expect(cache.get(bob, emailIdOf(i)), emailOf(i));
      }
    });

    test('SHOULD NOT evict when the email put again is already cached at the limit', () {
      for (var i = 0; i < EmailLoadedCache.limit; i++) {
        cache.put(bob, emailIdOf(i), emailOf(i));
      }

      cache.put(bob, emailIdOf(5), emailOf(5, preview: 'body 99'));

      expect(cache.get(bob, emailIdOf(0)), emailOf(0));
      expect(cache.get(bob, emailIdOf(5)), emailOf(5, preview: 'body 99'));
    });

    test('markReceiptSent drops only the given email', () {
      cache.put(bob, emailIdOf(1), emailOf(1));
      cache.put(bob, emailIdOf(2), emailOf(2));

      cache.markReceiptSent(bob, emailIdOf(1));

      expect(cache.get(bob, emailIdOf(1)), isNull);
      expect(cache.get(bob, emailIdOf(2)), emailOf(2));
    });

    test('SHOULD NOT drop the emails of the shown account for a receipt of another account', () {
      cache.put(bob, emailIdOf(1), emailOf(1));

      cache.markReceiptSent(carol, emailIdOf(1));

      expect(cache.get(bob, emailIdOf(1)), emailOf(1));
      expect(cache.isStaleAfterReceipt(emailOf(1)), isFalse);
    });

    test('SHOULD NOT cache a copy without \$MDNSent after a receipt was sent for it', () {
      cache.markReceiptSent(bob, emailIdOf(1));

      cache.put(bob, emailIdOf(1), emailOf(1));

      expect(cache.get(bob, emailIdOf(1)), isNull);
      expect(cache.isStaleAfterReceipt(emailOf(1)), isTrue);
    });

    test('caches a copy with \$MDNSent after a receipt was sent for it', () {
      final withMdnSent = emailOf(1).updatedEmail(newKeywords: {KeyWordIdentifier.mdnSent: true});
      cache.markReceiptSent(bob, emailIdOf(1));

      cache.put(bob, emailIdOf(1), withMdnSent);

      expect(cache.get(bob, emailIdOf(1)), withMdnSent);
      expect(cache.isStaleAfterReceipt(withMdnSent), isFalse);
    });

    test('SHOULD NOT treat a copy as stale when no receipt was sent for it', () {
      cache.markReceiptSent(bob, emailIdOf(2));

      expect(cache.isStaleAfterReceipt(emailOf(1)), isFalse);
    });

    test('forgets the receipts sent when another account puts an email', () {
      cache.markReceiptSent(bob, emailIdOf(1));

      cache.put(carol, emailIdOf(1), emailOf(1));

      expect(cache.get(carol, emailIdOf(1)), emailOf(1));
    });

    test('keeps an email read again ahead of older ones when evicting', () {
      for (var i = 0; i < EmailLoadedCache.limit; i++) {
        cache.put(bob, emailIdOf(i), emailOf(i));
      }

      cache.get(bob, emailIdOf(0));
      cache.put(bob, emailIdOf(99), emailOf(99));

      expect(cache.get(bob, emailIdOf(0)), emailOf(0));
      expect(cache.get(bob, emailIdOf(1)), isNull);
    });

    test('clear drops every email and the account', () {
      cache.put(bob, emailIdOf(1), emailOf(1));

      cache.clear();

      expect(cache.get(bob, emailIdOf(1)), isNull);
    });
  });
}
