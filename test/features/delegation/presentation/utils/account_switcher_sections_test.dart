import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switcher_sections.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  late AppLocalizations l10n;

  setUpAll(() {
    l10n = AppLocalizations();
  });

  Widget avatar(String email, String? contactName) => Text('$email|$contactName');

  group('buildAccountSwitcherSections', () {
    test('puts my mailbox first and every delegated account under Delegated to you', () {
      final sections = buildAccountSwitcherSections(
        session: DelegationFixtures.session(),
        l10n: l10n,
        avatarFor: avatar,
        contactNameFor: (_) => null,
      );

      expect(sections, hasLength(2));
      expect(sections[0].title, l10n.yourMailbox);
      expect(sections[0].items.single.id, DelegationFixtures.aliceAccountId);
      expect(sections[0].items.single.name, DelegationFixtures.aliceAddress);

      expect(sections[1].title, l10n.delegatedToYou);
      expect(
        sections[1].items.map((item) => item.id),
        [DelegationFixtures.bobAccountId, DelegationFixtures.carolAccountId],
      );
      expect(
        sections[1].items.map((item) => item.name),
        [DelegationFixtures.bobAddress, DelegationFixtures.carolAddress],
      );
    });

    test('omits the delegated section items when the session lists none', () {
      final sections = buildAccountSwitcherSections(
        session: DelegationFixtures.session(listsBob: false, listsCarol: false),
        l10n: l10n,
        avatarFor: avatar,
        contactNameFor: (_) => null,
      );

      expect(sections[1].items, isEmpty);
    });

    test('labels a delegated mailbox with its owner contact name and the address below', () {
      final sections = buildAccountSwitcherSections(
        session: DelegationFixtures.session(),
        l10n: l10n,
        avatarFor: avatar,
        contactNameFor: (email) => email == DelegationFixtures.bobAddress ? 'Bob Builder' : null,
      );

      final bobItem = sections[1].items.first;
      expect(bobItem.name, 'Bob Builder');
      expect(bobItem.email, DelegationFixtures.bobAddress);
      final carolItem = sections[1].items.last;
      expect(carolItem.name, DelegationFixtures.carolAddress);
      expect(carolItem.email, isNull);
      expect((bobItem.avatar as Text).data, '${DelegationFixtures.bobAddress}|Bob Builder');
      expect((carolItem.avatar as Text).data, '${DelegationFixtures.carolAddress}|null');
      expect(sections[0].items.single.name, DelegationFixtures.aliceAddress);
      expect(sections[0].items.single.email, isNull);
    });

    test('labels my mailbox with my contact name and the address below', () {
      final sections = buildAccountSwitcherSections(
        session: DelegationFixtures.session(),
        l10n: l10n,
        avatarFor: avatar,
        contactNameFor: (email) => email == DelegationFixtures.aliceAddress ? 'Alice Archer' : null,
      );

      expect(sections[0].items.single.name, 'Alice Archer');
      expect(sections[0].items.single.email, DelegationFixtures.aliceAddress);
    });
  });
}
