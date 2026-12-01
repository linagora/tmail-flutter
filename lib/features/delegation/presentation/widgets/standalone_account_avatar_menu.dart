import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/views/image/avatar_builder.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_capabilities.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegation_enabled_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switch_failure_toast.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switcher_sections.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switcher_visibility.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/account_switcher_avatar.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/profile_setting/profile_setting_action_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/profile_setting_icon.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/profile_setting_menu_overlay.dart'
    show OnProfileSettingActionTypeClick;
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';

/// Stand-alone avatar menu with account sections when delegation is on.
class StandaloneAccountAvatarMenu extends ConsumerWidget {
  final String ownEmailAddress;
  final List<ProfileSettingActionType> settingActionTypes;
  final OnProfileSettingActionTypeClick onProfileSettingActionTypeClick;

  const StandaloneAccountAvatarMenu({
    super.key,
    required this.ownEmailAddress,
    required this.settingActionTypes,
    required this.onProfileSettingActionTypeClick,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delegationEnabled = ref.watch(delegationEnabledProvider);
    final activeAccount = ref.watch(activeAccountProvider);

    if (!canShowAccountSwitcher(
      delegationEnabled: delegationEnabled,
      session: activeAccount?.session,
    )) {
      return ProfileSettingIcon(
        key: const ValueKey(UiKeys.userAvatar),
        ownEmailAddress: ownEmailAddress,
        ownDisplayName: activeAccount == null
            ? null
            : ref.watch(contactNameProvider(activeAccount.session, ownEmailAddress)).value,
        settingActionTypes: settingActionTypes,
        onProfileSettingActionTypeClick: onProfileSettingActionTypeClick,
      );
    }

    return _DelegationAvatarMenu(
      activeAccount: activeAccount!,
      settingActionTypes: settingActionTypes,
      onProfileSettingActionTypeClick: onProfileSettingActionTypeClick,
    );
  }
}

class _DelegationAvatarMenu extends ConsumerStatefulWidget {
  final ActiveAccount activeAccount;
  final List<ProfileSettingActionType> settingActionTypes;
  final OnProfileSettingActionTypeClick onProfileSettingActionTypeClick;

  const _DelegationAvatarMenu({
    required this.activeAccount,
    required this.settingActionTypes,
    required this.onProfileSettingActionTypeClick,
  });

  @override
  ConsumerState<_DelegationAvatarMenu> createState() =>
      _DelegationAvatarMenuState();
}

class _DelegationAvatarMenuState extends ConsumerState<_DelegationAvatarMenu> {
  bool get _canManageAccount => widget.settingActionTypes
      .contains(ProfileSettingActionType.manageAccount);

  @override
  Widget build(BuildContext context) {
    final isSwitching = ref.watch(accountSwitchProvider).isSwitching;
    final shown = ref.watch(activeAccountProvider) ?? widget.activeAccount;
    final l10n = AppLocalizations.of(context);
    final style = LinagoraAccountSwitcherStyle.material().avatarMenu().copyWith(
      menuOffset: 8,
      menuMaxHeight: MediaQuery.sizeOf(context).height * 0.7,
    );
    final sections = buildAccountSwitcherSections(
      session: shown.session,
      l10n: l10n,
      avatarFor: (email, name) => accountSwitcherAvatar(email, style.tileStyle.avatarSize, name: name),
      contactNameFor: (email) => ref.watch(contactNameProvider(shown.session, email)).value,
    );
    final headerContactName =
        ref.watch(contactNameProvider(shown.session, shown.ownerEmailAddress)).value;
    final mineEmail = shown.session.getOwnEmailAddressOrEmpty();
    final mineContactName = ref.watch(contactNameProvider(shown.session, mineEmail)).value;

    return IgnorePointer(
      ignoring: isSwitching,
      child: Opacity(
        opacity: isSwitching ? 0.5 : 1,
        child: LinagoraAccountSwitcher<AccountId>(
          key: const ValueKey(UiKeys.userAvatar),
          semanticLabel: l10n.accountSwitcherMenu,
          menuSemanticLabel: l10n.accountSwitcherMenu,
          style: style,
          sections: sections,
          selectedId: shown.accountId,
          onSelected: (accountId) {
            // Unfocus before switchTo rebuilds the dashboard or web
            // ModalScope keeps a child whose enclosingScope is already null.
            FocusManager.instance.primaryFocus?.unfocus();
            switchShownAccountOrToastFailure(
              context: context,
              ref: ref,
              shown: shown,
              targetAccountId: accountId,
            );
          },
          triggerBuilder: (context, state) => _focusRing(
            showsFocusHighlight: state.showsFocusHighlight,
            child: _avatarTrigger(shown, headerContactName, (email: mineEmail, name: mineContactName)),
          ),
          header: LinagoraAccountMenuHeader(
            style: style,
            avatar: accountSwitcherAvatar(
              shown.ownerEmailAddress,
              style.headerAvatarSize,
              name: headerContactName,
            ),
            name: headerContactName ?? shown.ownerEmailAddress,
            email: headerContactName == null ? null : shown.ownerEmailAddress,
            onCopyEmail: () => _copyEmail(shown.ownerEmailAddress),
            copyTooltip: l10n.copy,
            badge: ShownAccountCapabilities.of(shown).showsViewingOwnerChrome
                ? _delegatedBadge(l10n.delegatedMailbox)
                : null,
          ),
          footerBuilder: (context, closeMenu) => _buildFooter(
            style: style,
            l10n: l10n,
            closeMenu: closeMenu,
          ),
          // The composer editor is an iframe on web and takes the clicks of Flutter content above it.
          overlayWrapper: (overlay) => PointerInterceptor(child: overlay),
        ),
      ),
    );
  }

  Widget _focusRing({required bool showsFocusHighlight, required Widget child}) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: showsFocusHighlight
            ? Border.all(color: AppColor.primaryColor, width: 2)
            : null,
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }

  /// Single avatar on mine. Stacked mine+owner while viewing delegated (Figma).
  Widget _avatarTrigger(ActiveAccount shown, String? ownerContactName, ({String email, String? name}) mine) {
    // Nav trigger matches Figma (~40). Menu header uses DS headerAvatarSize.
    const size = 40.0;
    if (!ShownAccountCapabilities.of(shown).showsViewingOwnerChrome) {
      return (AvatarBuilder()
            ..text(avatarInitial(shown.ownerEmailAddress, ownerContactName))
            ..backgroundColor(Colors.white)
            ..textColor(Colors.black)
            ..size(size)
            ..addBoxShadows([
              const BoxShadow(
                color: AppColor.colorShadowBgContentEmail,
                spreadRadius: 1,
                blurRadius: 1,
                offset: Offset.zero,
              ),
            ]))
          .build();
    }

    final stackStyle = LinagoraStackedAvatarsStyle.material().copyWith(
      size: size,
      overlap: 14,
    );
    return SizedBox(
      width: size + (size - stackStyle.overlap),
      height: size,
      child: LinagoraStackedAvatars(
        style: stackStyle,
        avatars: [
          accountSwitcherAvatar(shown.ownerEmailAddress, size, name: ownerContactName),
          accountSwitcherAvatar(mine.email, size, name: mine.name),
        ],
      ),
    );
  }

  Widget _buildFooter({
    required LinagoraAccountSwitcherStyle style,
    required AppLocalizations l10n,
    required VoidCallback closeMenu,
  }) {
    return LinagoraAccountMenuActions(
      style: style,
      manageLabel: l10n.manage_account,
      signOutLabel: l10n.sign_out,
      // Null hides the Manage row in DS (blocked while delegated).
      onManageAccount: _canManageAccount
          ? () {
              closeMenu();
              widget.onProfileSettingActionTypeClick(
                ProfileSettingActionType.manageAccount,
              );
            }
          : null,
      onSignOut: () {
        closeMenu();
        widget.onProfileSettingActionTypeClick(
          ProfileSettingActionType.signOut,
        );
      },
    );
  }

  Widget _delegatedBadge(String label) {
    // Figma stand-alone: light blue pill, blue label.
    const blue = Color(0xFF0A84FF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: blue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: blue,
        ),
      ),
    );
  }

  void _copyEmail(String email) {
    Clipboard.setData(ClipboardData(text: email));
    ref.read(appToastProvider).showToastSuccessMessage(
      context,
      AppLocalizations.of(context).email_address_copied_to_clipboard,
    );
  }
}

