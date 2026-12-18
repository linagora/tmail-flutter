import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/switch_label_button_widget.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

typedef OnDelegateSendAsChanged = void Function(bool sendAs);

/// "Send as me" switch of one delegate: off, the delegate only sends on my behalf.
class DelegateSendAsSwitch extends ConsumerWidget {
  static final ImagePaths _imagePaths = ImagePaths();

  final Session session;
  final String username;
  final bool sendAs;

  /// Null while a change is on its way, which disables the switch.
  final OnDelegateSendAsChanged? onChanged;

  const DelegateSendAsSwitch({
    super.key,
    required this.session,
    required this.username,
    required this.sendAs,
    required this.onChanged,
  });

  static Key keyFor(String username) => ValueKey('${UiKeys.delegateSendAsSwitchPrefix}$username');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final name = ref.watch(contactNameProvider(session, username)).value ?? username;
    final onChanged = this.onChanged;
    final onToggle = onChanged == null ? null : () => onChanged(!sendAs);
    return Semantics(
      label: l10n.letDelegateSendAsYou(name),
      toggled: sendAs,
      enabled: onToggle != null,
      onTap: onToggle,
      excludeSemantics: true,
      child: Opacity(
        opacity: onToggle == null ? 0.5 : 1,
        child: SwitchLabelButtonWidget(
          key: keyFor(username),
          imagePaths: _imagePaths,
          isActive: sendAs,
          label: l10n.sendAsMe,
          onSwitchAction: onToggle,
          isLabelFirst: true,
        ),
      ),
    );
  }
}
