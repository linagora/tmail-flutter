import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';

class DelegationConstants {
  DelegationConstants._();

  static final CapabilityIdentifier delegationCapability =
      CapabilityIdentifier(Uri.parse('urn:apache:james:params:jmap:delegation'));

  /// Delegation capability property: the owner can let a delegate send only on their behalf.
  static const String sendAsSupportedProperty = 'sendAsSupported';
}
