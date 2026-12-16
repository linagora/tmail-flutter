import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:delegation/model/delegate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/autocomplete/auto_complete_pattern.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/base/widget/circle_loading_widget.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/domain/state/get_autocomplete_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/my_delegates_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/delegate_send_as_switch.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/delegation_person_tile.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/delegation/add_delegates/add_delegates_dialog.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/delegation/remove_delegate_dialog.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';

/// "By me" tab of Settings › Delegation: my delegates, who can use my mailbox. See ADR-0115.
class MyDelegatesSection extends ConsumerStatefulWidget {
  final Session session;

  const MyDelegatesSection({super.key, required this.session});

  @override
  ConsumerState<MyDelegatesSection> createState() => _MyDelegatesSectionState();
}

class _MyDelegatesSectionState extends ConsumerState<MyDelegatesSection> {
  /// Delegates whose send-as change is on its way: each switch waits for its own.
  final Set<String> _changingSendAsIds = {};

  /// From this width the name and address keep about 200 px beside the switch and remove button.
  static const double _inlineSendAsMinWidth = 480;

  /// The body text size of a delegate row, where the system text scale is read.
  static const double _rowFontSize = 14;

  static final Widget _shareIllustration = SvgPicture.asset(
    LinagoraDesignImages.emptyCardShareIcon,
    package: LinagoraDesignImages.packageName,
  );

  @override
  void initState() {
    super.initState();
    // The provider cannot change while the tree builds.
    Future.microtask(_load);
  }

  void _load() {
    if (!mounted) return;
    ref.read(myDelegatesProvider.notifier).load(widget.session);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final delegates = ref.watch(myDelegatesProvider);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.myDelegatesExplanation,
            style: ThemeUtils.textStyleBodyBody3(color: AppColor.steelGrayA540),
          ),
          const SizedBox(height: 24),
          ...switch (delegates) {
            AsyncData(:final value) => [
                Text(
                  l10n.whoHasAccessToYourMailbox,
                  style: ThemeUtils.textStyleInter500().copyWith(fontSize: 14, color: Colors.black),
                ),
                const SizedBox(height: 12),
                if (value.isEmpty)
                  _buildEmptyCard(l10n)
                else ...[
                  _buildList(l10n, value),
                  const SizedBox(height: 16),
                  _buildAddButton(l10n),
                ],
              ],
            AsyncError() => [
                LinagoraEmptyCard(
                  title: l10n.couldNotLoadDelegates,
                  action: LinagoraEmptyCardAction(label: l10n.retry, onPressed: _load),
                ),
              ],
            _ => [const Center(child: CircleLoadingWidget())],
          },
        ],
      ),
    );
  }

  Widget _buildEmptyCard(AppLocalizations l10n) {
    return LinagoraEmptyCard(
      key: const ValueKey(UiKeys.myDelegatesEmptyCard),
      illustration: _shareIllustration,
      title: l10n.noOneHasAccessYet,
      message: l10n.noOneHasAccessYetMessage,
      action: LinagoraEmptyCardAction(
        label: l10n.addDelegate,
        icon: Icons.add,
        onPressed: _openAddDialog,
      ),
    );
  }

  Widget _buildList(AppLocalizations l10n, List<Delegate> delegates) {
    return LinagoraTileGroup(
      key: const ValueKey(UiKeys.myDelegatesList),
      children: [
        for (final delegate in delegates) _buildRow(l10n, delegate),
      ],
    );
  }

  Widget _buildRow(AppLocalizations l10n, Delegate delegate) {
    final removeAction = LinagoraPersonTileAction(
      key: LinagoraPersonTile.actionKeyFor(delegate.username),
      tooltip: l10n.removeAccess,
      onPressed: () => _openRemoveDialog(delegate),
    );
    // Before the server has it, every delegate sends as me.
    if (!widget.session.supportsDelegateSendAs) return _buildTile(delegate, action: removeAction);
    final sendAsSwitch = DelegateSendAsSwitch(
      session: widget.session,
      username: delegate.username,
      sendAs: delegate.isSendingAs,
      onChanged: _changingSendAsIds.contains(delegate.id.value) ? null : (sendAs) => _changeSendAs(delegate, sendAs),
    );
    return LayoutBuilder(
      // Larger text needs more room beside the name, so the breakpoint grows with it.
      builder: (context, constraints) =>
          constraints.maxWidth >= _inlineSendAsMinWidth * _textGrowthOf(context)
          ? _buildInlineRow(delegate, sendAsSwitch, removeAction)
          : _buildStackedRow(delegate, sendAsSwitch, removeAction),
    );
  }

  // Android 14+ scales text nonlinearly and leaves large sizes almost unchanged, so the growth is read at the row's text size, never at the width.
  static double _textGrowthOf(BuildContext context) => MediaQuery.textScalerOf(context).scale(_rowFontSize) / _rowFontSize;

  Widget _buildTile(Delegate delegate, {LinagoraPersonTileAction? action}) =>
      DelegationPersonTile(session: widget.session, emailAddress: delegate.username, action: action);

  /// One line like the web reference: name, then "Send as me" and its switch, then remove.
  Widget _buildInlineRow(Delegate delegate, Widget sendAsSwitch, LinagoraPersonTileAction removeAction) {
    final tokens = LinagoraPersonTileStyle.material();
    return Row(
      children: [
        Expanded(child: _buildTile(delegate)),
        sendAsSwitch,
        Padding(
          padding: EdgeInsetsDirectional.only(start: tokens.avatarGap, end: tokens.actionEndPadding),
          child: _buildRemoveButton(tokens, removeAction),
        ),
      ],
    );
  }

  /// A narrow screen keeps the whole line for the name and address, so the switch goes below.
  Widget _buildStackedRow(Delegate delegate, Widget sendAsSwitch, LinagoraPersonTileAction removeAction) {
    final tokens = LinagoraPersonTileStyle.material();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTile(delegate, action: removeAction),
        Padding(
          padding: tokens.padding.copyWith(start: tokens.padding.start + tokens.avatarSize + tokens.avatarGap, top: 0),
          child: sendAsSwitch,
        ),
      ],
    );
  }

  /// The tile's own remove button, which it cannot place after a trailing widget.
  // shortcut: copies the design-system tile's action, replace it once LinagoraPersonTile offers a trailing slot.
  Widget _buildRemoveButton(LinagoraPersonTileStyle tokens, LinagoraPersonTileAction action) => IconButton(
        key: action.key,
        tooltip: action.tooltip,
        onPressed: action.onPressed,
        constraints: BoxConstraints.tightFor(width: tokens.actionButtonSize, height: tokens.actionButtonSize),
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: SvgPicture.asset(
          LinagoraDesignImages.deleteIcon,
          package: LinagoraDesignImages.packageName,
          width: tokens.actionIconSize,
          height: tokens.actionIconSize,
          colorFilter: ColorFilter.mode(tokens.actionIconColor, BlendMode.srcIn),
        ),
      );

  Future<void> _changeSendAs(Delegate delegate, bool sendAs) async {
    // A second tap can land before the rebuild that disables the switch.
    if (_changingSendAsIds.contains(delegate.id.value)) return;
    setState(() => _changingSendAsIds.add(delegate.id.value));
    final isChanged = await ref.read(myDelegatesProvider.notifier).updateSendAs(widget.session, delegate, sendAs);
    if (!mounted) return;
    setState(() => _changingSendAsIds.remove(delegate.id.value));
    if (!isChanged) {
      ref.read(appToastProvider).showToastErrorMessage(context, AppLocalizations.of(context).couldNotChangeDelegateSendAs);
    }
  }

  Widget _buildAddButton(AppLocalizations l10n) {
    // Same button as the empty card's, since the app theme's primary is not the brand blue.
    final tokens = LinagoraEmptyCardStyle.material();
    return LinagoraButton(
      key: const ValueKey(UiKeys.myDelegatesAddButton),
      label: l10n.addDelegate,
      icon: Icons.add,
      onPressed: _openAddDialog,
      minimumHeight: tokens.actionHeight,
      padding: tokens.actionButtonPadding,
      iconSize: tokens.actionIconSize,
      backgroundColor: tokens.actionBackgroundColor,
      foregroundColor: tokens.actionForegroundColor,
    );
  }

  void _openAddDialog() {
    final listVersion = ref.read(myDelegatesProvider.notifier).listVersion;
    AddDelegatesDialog.show(AddDelegatesDialog(
      session: widget.session,
      loadSuggestions: _loadSuggestions,
      onDelegatesAdded: (result) => _showReread(result.delegates, listVersion),
      onAddFailed: _load,
    ));
  }

  void _openRemoveDialog(Delegate delegate) {
    final listVersion = ref.read(myDelegatesProvider.notifier).listVersion;
    RemoveDelegateDialog.show(RemoveDelegateDialog(
      session: widget.session,
      delegate: delegate,
      onDelegateRemoved: (result) => _showReread(result.delegates, listVersion),
      onRemoveFailed: _load,
    ));
  }

  /// Shows the list the add or remove request re-read, as of the list shown when its dialog opened.
  void _showReread(List<Delegate>? delegates, int listVersion) {
    if (!mounted) return;
    ref.read(myDelegatesProvider.notifier).showReread(widget.session, delegates, listVersion: listVersion);
  }

  Future<List<EmailAddress>> _loadSuggestions(String query, {int? limit}) async {
    final interactor = ref.read(delegateAutoCompleteInteractorProvider(widget.session));
    if (interactor == null) return [];
    final result = await interactor.execute(AutoCompletePattern(
      word: query,
      limit: limit,
      accountId: widget.session.accountId,
    ));
    return result.fold(
      (_) => [],
      (success) => success is GetAutoCompleteSuccess ? success.listEmailAddress : [],
    );
  }
}
