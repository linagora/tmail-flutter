import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

/// Forwards to [composerRestrictedDistributionProvider] and [composerRestrictedDistributionRequiredProvider], the single sources of truth, and keeps only the listeners of open composers.
class RiverpodComposerRestrictedDistributionSource implements ComposerRestrictedDistributionSource {
  final ProviderContainer _container;
  final Map<String?, ProviderSubscription<RestrictedDistributionStatus>> _dropListeners = {};

  RiverpodComposerRestrictedDistributionSource(this._container);

  ComposerRestrictedDistribution _notifierOf(String? composerId) =>
      _container.read(composerRestrictedDistributionProvider(composerId).notifier);

  @override
  RestrictedDistributionStatus get accountStatus => _container.read(restrictedDistributionStatusProvider);

  @override
  void loadAccountStatus() => _container.read(restrictedDistributionStatusProvider);

  @override
  // Not through the auto-disposed sent provider: a one-off read of it would schedule its disposal.
  bool isRestrictedOf(String? composerId) =>
      accountStatus != RestrictedDistributionStatus.off && _container.read(composerRestrictedDistributionProvider(composerId));

  @override
  void setRestricted(String? composerId, bool isRestricted) => _notifierOf(composerId).set(isRestricted);

  @override
  void toggle(String? composerId) {
    if (isRequiredOf(composerId)) return;
    _notifierOf(composerId).toggle();
  }

  @override
  void listenRestrictionDropped(String? composerId, VoidCallback onDropped) {
    _dropListeners.remove(composerId)?.close();
    _dropListeners[composerId] = _container.listen(
      restrictedDistributionStatusProvider,
      (_, next) {
        if (next == RestrictedDistributionStatus.off && _container.read(composerRestrictedDistributionProvider(composerId))) {
          onDropped();
        }
      },
    );
  }

  @override
  bool isRequiredOf(String? composerId) =>
      accountStatus != RestrictedDistributionStatus.off &&
      _container.read(composerRestrictedDistributionRequiredProvider(composerId));

  @override
  void setRequired(String? composerId, bool isRequired) {
    _container.read(composerRestrictedDistributionRequiredProvider(composerId).notifier).set(isRequired);
    if (isRequired) setRestricted(composerId, true);
  }

  @override
  void clear(String? composerId) {
    _dropListeners.remove(composerId)?.close();
    _container.invalidate(composerRestrictedDistributionProvider(composerId));
    _container.invalidate(composerRestrictedDistributionRequiredProvider(composerId));
  }
}
