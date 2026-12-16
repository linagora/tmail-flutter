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
}
