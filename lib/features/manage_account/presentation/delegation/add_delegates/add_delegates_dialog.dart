import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:core/presentation/views/dialog/modal_list_action_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/switch_label_button_widget.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/add_delegates_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/add_delegates_form.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/add_delegates_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/my_delegates_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/delegation/add_delegates/delegate_address_field.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/delegation/delegation_dialog_frame.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';
import 'package:tmail_ui_user/main/routes/dialog_router.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

typedef OnDelegatesAdded = void Function(AddDelegatesResult result);

/// Pick addresses as chips, then Add sends one `Delegate/set`. See ADR-0115.
class AddDelegatesDialog extends ConsumerWidget {
  static final LinagoraDialogStyle _tokens = DelegationDialogFrame.tokens;
  static final ImagePaths _imagePaths = ImagePaths();

  final Session session;
  final DelegateSuggestionLoader loadSuggestions;
  final OnDelegatesAdded onDelegatesAdded;

  /// The outcome is unknown, so the caller marks its list stale.
  final VoidCallback onAddFailed;

  const AddDelegatesDialog({
    super.key,
    required this.session,
    required this.loadSuggestions,
    required this.onDelegatesAdded,
    required this.onAddFailed,
  });

  static Future<void> show(AddDelegatesDialog dialog) {
    return DialogRouter().openDialogModal(child: dialog, dialogLabel: UiKeys.addDelegatesDialog);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final form = ref.watch(addDelegatesProvider);
    // Listened so the list loads once while the dialog is open, and refuses chips picked before it did.
    ref.listen(teamMailboxEmailsProvider(session), (_, lookup) {
      final teamMailboxEmails = lookup.value;
      if (teamMailboxEmails != null) ref.read(addDelegatesProvider.notifier).refuseTeamMailboxes(teamMailboxEmails);
    });

    return DelegationDialogFrame(
      key: const ValueKey(UiKeys.addDelegatesDialog),
      title: l10n.delegateMailboxAccount,
      isBusy: form.isSubmitting,
      content: _buildContent(context, ref, l10n, form),
      footer: _buildFooter(context, ref, l10n, form),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AddDelegatesForm form,
  ) {
    final hasRejected = form.candidates.any((candidate) => candidate.isRejected);
    final refusalMessage = _refusalMessage(l10n, form.refusal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildExplanation(l10n.addDelegatesExplanation),
        SizedBox(height: _tokens.contentGap),
        DelegateAddressField(
          candidates: form.candidates,
          loadSuggestions: (query, {limit}) => _loadAllowedSuggestions(ref, query, limit: limit),
          onPick: (emailAddress) => _pick(context, ref, emailAddress),
          onUnpick: ref.read(addDelegatesProvider.notifier).unpick,
          onTyped: (text) => ref.read(addDelegatesProvider.notifier).typeAddress(
                text,
                ownUsername: session.username.value,
                delegateUsernames: _delegateUsernames(ref),
                teamMailboxEmails: _teamMailboxEmails(ref),
              ),
          // A chip picked while the request runs would never be sent.
          isEnabled: !form.isSubmitting,
        ),
        if (refusalMessage != null) _buildError(refusalMessage, key: UiKeys.addDelegatesRefusalMessage),
        if (form.hasDroppedTeamMailboxes && form.refusal?.reason != DelegateAddressRefusal.teamMailbox)
          _buildError(l10n.cannotDelegateToTeamMailbox, key: UiKeys.addDelegatesDroppedTeamMailboxesMessage),
        if (hasRejected) _buildError(l10n.someDelegatesCouldNotBeAdded),
        if (session.supportsDelegateSendAs) ...[
          SizedBox(height: _tokens.contentGap),
          _buildSendAsSwitch(ref, l10n, form),
        ],
      ],
    );
  }

  Widget _buildSendAsSwitch(WidgetRef ref, AppLocalizations l10n, AddDelegatesForm form) {
    final onToggle = form.isSubmitting ? null : () => ref.read(addDelegatesProvider.notifier).setSendAs(!form.sendAs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Semantics(
            toggled: form.sendAs,
            enabled: onToggle != null,
            onTap: onToggle,
            child: SwitchLabelButtonWidget(
              key: const ValueKey(UiKeys.addDelegatesSendAsSwitch),
              imagePaths: _imagePaths,
              isActive: form.sendAs,
              label: l10n.sendAsMe,
              onSwitchAction: onToggle,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          form.sendAs ? l10n.delegatesCanSendAsYou : l10n.delegatesCanSendOnlyOnYourBehalf,
          style: ThemeUtils.textStyleBodyBody3(color: AppColor.steelGrayA540),
        ),
      ],
    );
  }

  Widget _buildError(String message, {String? key}) {
    return Padding(
      key: key == null ? null : ValueKey(key),
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        message,
        style: ThemeUtils.textStyleBodyBody3(color: AppColor.redFF3347),
      ),
    );
  }

  Widget _buildExplanation(String text) {
    return Text(text, style: _tokens.messageTextStyle);
  }

  Widget _buildFooter(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AddDelegatesForm form,
  ) {
    return ModalListActionButtonWidget(
      padding: _tokens.fixedFooterPadding,
      negativeLabel: l10n.cancel,
      positiveLabel: l10n.addDelegate,
      negativeKey: const ValueKey(UiKeys.addDelegatesCancelButton),
      positiveKey: const ValueKey(UiKeys.addDelegatesSubmitButton),
      isPositiveActionEnabled: form.canAdd && !form.isSubmitting,
      isProgressing: form.isSubmitting,
      onNegativeAction: () {
        if (!form.isSubmitting) popBack();
      },
      onPositiveAction: () => _add(context, ref),
    );
  }

  /// A typed address not yet a chip is picked first, so Add never drops it. Refused, it stays to be fixed.
  void _add(BuildContext context, WidgetRef ref) {
    final form = ref.read(addDelegatesProvider);
    if (form.isSubmitting) return;
    final pendingAddress = form.pendingAddress.trim();
    if (pendingAddress.isNotEmpty && !_pick(context, ref, EmailAddress(null, pendingAddress))) return;
    _submit(context, ref);
  }

  Future<List<EmailAddress>> _loadAllowedSuggestions(WidgetRef ref, String query, {int? limit}) async {
    final contacts = await loadSuggestions(query, limit: limit);
    if (!ref.context.mounted) return const [];
    // Read after the search, so a list loaded meanwhile counts.
    final ownUsername = session.username.value.toLowerCase();
    final excluded = {
      ownUsername,
      ..._delegateUsernames(ref),
      ..._teamMailboxEmails(ref),
    }.map((username) => username.toLowerCase()).toSet();
    final ownDomain = EmailUtils.getDomainByEmailAddress(ownUsername);
    return contacts.where((contact) {
      final address = contact.emailAddress.toLowerCase();
      return !excluded.contains(address) &&
          (ownDomain.isEmpty || EmailUtils.getDomainByEmailAddress(address) == ownDomain);
    }).toList();
  }

  /// Read at each use, so a list re-read while the dialog is open counts.
  Set<String> _delegateUsernames(WidgetRef ref) => ref.read(myDelegatesProvider.notifier).lastUsernames;

  /// Empty while loading, so picks never wait on it. Chips picked meanwhile are re-checked once it loads.
  Set<String> _teamMailboxEmails(WidgetRef ref) => ref.read(teamMailboxEmailsProvider(session)).value ?? const {};

  bool _pick(BuildContext context, WidgetRef ref, EmailAddress emailAddress) {
    final refusal = ref.read(addDelegatesProvider.notifier).pick(
          emailAddress,
          ownUsername: session.username.value,
          delegateUsernames: _delegateUsernames(ref),
          teamMailboxEmails: _teamMailboxEmails(ref),
        );
    return refusal == null || refusal == DelegateAddressRefusal.alreadyPicked;
  }

  String? _refusalMessage(AppLocalizations l10n, RefusedDelegateAddress? refusal) {
    return switch (refusal?.reason) {
      null ||
      DelegateAddressRefusal.unfinishedOwnDomain ||
      DelegateAddressRefusal.alreadyPicked ||
      DelegateAddressRefusal.submitting =>
        null,
      DelegateAddressRefusal.invalid => l10n.invalidDelegateEmailAddress,
      DelegateAddressRefusal.otherDomain => l10n.delegateNotInYourDomain,
      DelegateAddressRefusal.teamMailbox => l10n.cannotDelegateToTeamMailbox,
      DelegateAddressRefusal.yourself => l10n.cannotDelegateToYourself,
      DelegateAddressRefusal.alreadyDelegate => l10n.alreadyHasDelegateAccess(refusal!.address),
    };
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final toast = ref.read(appToastProvider);
    switch (await ref.read(addDelegatesProvider.notifier).submit(session)) {
      case AddDelegatesIgnored() || AddDelegatesFailed(wasRoutedAsUrgent: true):
        return;
      case AddDelegatesFailed():
        onAddFailed();
        if (context.mounted) toast.showToastErrorMessage(context, l10n.couldNotAddDelegates);
      case AddDelegatesSucceeded(:final result):
        onDelegatesAdded(result);
        if (context.mounted) _closeOnAdded(context, toast, l10n, result);
    }
  }

  void _closeOnAdded(BuildContext context, AppToast toast, AppLocalizations l10n, AddDelegatesResult result) {
    final addedMessage = _addedMessage(l10n, result.addedUsernames);
    if (addedMessage != null) toast.showToastSuccessMessage(context, addedMessage);
    if (result.rejectedUsernames.isEmpty) popBack();
  }

  String? _addedMessage(AppLocalizations l10n, List<String> addedUsernames) {
    return switch (addedUsernames.length) {
      0 => null,
      1 => l10n.delegateHasBeenAdded(addedUsernames.single),
      final count => l10n.delegatesHaveBeenAdded(count),
    };
  }
}
