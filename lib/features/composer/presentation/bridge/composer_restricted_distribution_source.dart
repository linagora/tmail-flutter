import 'package:flutter/foundation.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';

/// The only API the composer controller may use for restricted distribution, removed once it moves to Riverpod (ADR-0092).
abstract interface class ComposerRestrictedDistributionSource {
  /// The restricted distribution status of the shown account.
  RestrictedDistributionStatus get accountStatus;

  /// Starts loading [accountStatus], so a menu built once already sees it.
  void loadAccountStatus();

  /// Whether the email of [composerId] is sent restricted, never once the account is known to lack the dr label.
  bool isRestrictedOf(String? composerId);

  void setRestricted(String? composerId, bool isRestricted);

  void toggle(String? composerId);

  /// Calls [onDropped] each time the account status turns off while [composerId] is restricted, until [clear].
  void listenRestrictionDropped(String? composerId, VoidCallback onDropped);

  /// Drops the flag of [composerId] and its listener, for a closed composer.
  void clear(String? composerId);
}
