import 'package:delegation/utils/delegation_constants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_properties.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/capability/empty_capability.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  Session sessionWithDelegationCapability(CapabilityProperties capability) {
    final base = DelegationFixtures.session();
    return Session(
      {...base.capabilities, DelegationConstants.delegationCapability: capability},
      base.accounts,
      base.primaryAccounts,
      base.username,
      base.apiUrl,
      base.downloadUrl,
      base.uploadUrl,
      base.eventSourceUrl,
      base.state,
    );
  }

  group('SessionDelegationExtension.supportsDelegateSendAs', () {
    test('should be true when the delegation capability sets sendAsSupported', () {
      expect(DelegationFixtures.withSendAs(DelegationFixtures.session()).supportsDelegateSendAs, isTrue);
    });

    test('should be false when the delegation capability leaves sendAsSupported out', () {
      expect(DelegationFixtures.session().supportsDelegateSendAs, isFalse);
    });

    test('should be false when sendAsSupported is false', () {
      final session = sessionWithDelegationCapability(
        DefaultCapability({DelegationConstants.sendAsSupportedProperty: false}),
      );

      expect(session.supportsDelegateSendAs, isFalse);
    });

    test('should be false when sendAsSupported is not a boolean', () {
      final session = sessionWithDelegationCapability(
        DefaultCapability({DelegationConstants.sendAsSupportedProperty: 'true'}),
      );

      expect(session.supportsDelegateSendAs, isFalse);
    });

    test('should be false when the delegation capability has no properties', () {
      expect(sessionWithDelegationCapability(EmptyCapability()).supportsDelegateSendAs, isFalse);
    });

    test('should be false without the delegation capability', () {
      expect(DelegationFixtures.sessionWithoutDelegationCapability().supportsDelegateSendAs, isFalse);
    });
  });

  group('SessionDelegationExtension.mayLimitSendAs', () {
    test('should be true for a delegated account when the server supports sendAs', () {
      expect(DelegationFixtures.withSendAs(DelegationFixtures.session()).mayLimitSendAs(DelegationFixtures.bobAccountId), isTrue);
    });

    test('should be false for my own account', () {
      expect(DelegationFixtures.withSendAs(DelegationFixtures.session()).mayLimitSendAs(DelegationFixtures.aliceAccountId), isFalse);
    });

    test('should be false for an account the session no longer lists', () {
      expect(
        DelegationFixtures.withSendAs(DelegationFixtures.session(listsBob: false)).mayLimitSendAs(DelegationFixtures.bobAccountId),
        isFalse,
      );
    });

    test('should be false for a delegated account when the server does not support sendAs', () {
      expect(DelegationFixtures.session().mayLimitSendAs(DelegationFixtures.bobAccountId), isFalse);
    });
  });

  group('SessionDelegationExtension.composerAlwaysShowsFrom', () {
    test('should be true for a delegated account, whether or not the server supports sendAs', () {
      expect(DelegationFixtures.session().composerAlwaysShowsFrom(DelegationFixtures.bobAccountId), isTrue);
    });

    test('should be false for my own account', () {
      expect(DelegationFixtures.session().composerAlwaysShowsFrom(DelegationFixtures.aliceAccountId), isFalse);
    });

    test('should be false for an account the session no longer lists', () {
      expect(DelegationFixtures.session(listsBob: false).composerAlwaysShowsFrom(DelegationFixtures.bobAccountId), isFalse);
    });
  });
}
