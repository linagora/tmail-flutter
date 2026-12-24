import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

part 'composer_restricted_distribution_notifier.g.dart';

/// Whether the email of a composer is sent in restricted distribution, keyed by
/// composerId (null for the phone composer). Invalidated when the composer closes.
@Riverpod(keepAlive: true)
class ComposerRestrictedDistribution extends _$ComposerRestrictedDistribution {
  @override
  bool build(String? composerId) => false;

  void set(bool isRestricted) => state = isRestricted;

  void toggle() => state = !state;
}

/// What the composer sends: the flag is dropped once the account is known to lack the dr label.
@riverpod
bool composerRestrictedDistributionSent(Ref ref, String? composerId) =>
    ref.watch(restrictedDistributionStatusProvider) != RestrictedDistributionStatus.off &&
    ref.watch(composerRestrictedDistributionProvider(composerId));

/// Whether the restriction of a composer is required by the email it answers,
/// so that it cannot be turned off nor take a new recipient, keyed like
/// [ComposerRestrictedDistribution].
@Riverpod(keepAlive: true)
class ComposerRestrictedDistributionRequired extends _$ComposerRestrictedDistributionRequired {
  @override
  bool build(String? composerId) => false;

  void set(bool isRequired) => state = isRequired;
}

/// Whether the option and the recipients are locked: the requirement lapses once the account is known to lack the dr label.
@riverpod
bool composerRestrictedDistributionLocked(Ref ref, String? composerId) =>
    ref.watch(restrictedDistributionStatusProvider) != RestrictedDistributionStatus.off &&
    ref.watch(composerRestrictedDistributionRequiredProvider(composerId));
