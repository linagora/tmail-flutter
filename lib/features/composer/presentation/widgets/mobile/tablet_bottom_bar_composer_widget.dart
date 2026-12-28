import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:scribe/scribe/ai/presentation/widgets/button/ai_assistant_button.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/styles/popup_item_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile/tablet_bottom_bar_composer_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/restricted_distribution_option_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

class TabletBottomBarComposerWidget extends StatelessWidget {

  final ImagePaths imagePaths;
  final bool hasReadReceipt;
  final bool isMarkAsImportant;
  final VoidCallback deleteComposerAction;
  final VoidCallback saveToDraftAction;
  final VoidCallback sendMessageAction;
  final VoidCallback requestReadReceiptAction;
  final VoidCallback toggleMarkAsImportantAction;
  final String? composerId;
  final VoidCallback toggleRestrictedDistributionAction;
  final OnOpenAiAssistantModal? onOpenAiAssistantModal;
  final bool isSendingAnonymously;
  final VoidCallback? toggleSendAnonymouslyAction;
  final bool isSendingOnBehalf;
  /// Null unless the owner of the delegated mailbox lets me choose.
  final VoidCallback? toggleSendOnBehalfAction;

  const TabletBottomBarComposerWidget({
    super.key,
    required this.imagePaths,
    required this.hasReadReceipt,
    required this.isMarkAsImportant,
    required this.deleteComposerAction,
    required this.saveToDraftAction,
    required this.sendMessageAction,
    required this.requestReadReceiptAction,
    required this.toggleMarkAsImportantAction,
    required this.composerId,
    required this.toggleRestrictedDistributionAction,
    this.onOpenAiAssistantModal,
    this.isSendingAnonymously = false,
    this.toggleSendAnonymouslyAction,
    this.isSendingOnBehalf = false,
    this.toggleSendOnBehalfAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: TabletBottomBarComposerWidgetStyle.padding,
      color: TabletBottomBarComposerWidgetStyle.backgroundColor,
      child: PointerInterceptor(
        child: Row(
          children: [
            const Spacer(),
            if (onOpenAiAssistantModal != null) ...[
              AiAssistantButton(
                imagePaths: imagePaths,
                margin: const EdgeInsetsDirectional.only(
                  start: TabletBottomBarComposerWidgetStyle.space,
                ),
                onOpenAiAssistantModal: onOpenAiAssistantModal!,
              ),
              const SizedBox(width: TabletBottomBarComposerWidgetStyle.space),
            ],
            TMailButtonWidget.fromIcon(
              icon: imagePaths.icDeleteMailbox,
              borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
              padding: TabletBottomBarComposerWidgetStyle.iconPadding,
              iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
              tooltipMessage: AppLocalizations.of(context).delete,
              onTapActionCallback: deleteComposerAction,
            ),
            const SizedBox(width: TabletBottomBarComposerWidgetStyle.space),
            TMailButtonWidget.fromIcon(
              icon: imagePaths.icMarkAsImportant,
              borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
              padding: TabletBottomBarComposerWidgetStyle.iconPadding,
              iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
              iconColor: isMarkAsImportant
                  ? TabletBottomBarComposerWidgetStyle.selectedIconColor
                  : TabletBottomBarComposerWidgetStyle.iconColor,
              tooltipMessage: isMarkAsImportant
                  ? AppLocalizations.of(context).turnOffMarkAsImportant
                  : AppLocalizations.of(context).turnOnMarkAsImportant,
              onTapActionCallback: toggleMarkAsImportantAction,
            ),
            const SizedBox(width: TabletBottomBarComposerWidgetStyle.space),
            TMailButtonWidget.fromIcon(
              icon: imagePaths.icReadReceipt,
              borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
              padding: TabletBottomBarComposerWidgetStyle.iconPadding,
              iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
              iconColor: hasReadReceipt
                ? TabletBottomBarComposerWidgetStyle.selectedIconColor
                : TabletBottomBarComposerWidgetStyle.iconColor,
              tooltipMessage: hasReadReceipt
                ? AppLocalizations.of(context).turnOffRequestReadReceipt
                : AppLocalizations.of(context).turnOnRequestReadReceipt,
              onTapActionCallback: requestReadReceiptAction,
            ),
            if (toggleSendAnonymouslyAction != null) ...[
              const SizedBox(width: TabletBottomBarComposerWidgetStyle.space),
              TMailButtonWidget.fromIcon(
                key: const ValueKey(UiKeys.sendAnonymouslyButton),
                icon: imagePaths.icEyeOff,
                borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
                padding: TabletBottomBarComposerWidgetStyle.iconPadding,
                iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
                iconColor: isSendingAnonymously
                  ? TabletBottomBarComposerWidgetStyle.selectedIconColor
                  : TabletBottomBarComposerWidgetStyle.iconColor,
                tooltipMessage: isSendingAnonymously
                  ? AppLocalizations.of(context).turnOffSendAnonymously
                  : AppLocalizations.of(context).sendAnonymously,
                onTapActionCallback: toggleSendAnonymouslyAction,
              ),
            ],
            if (toggleSendOnBehalfAction != null) ...[
              const SizedBox(width: TabletBottomBarComposerWidgetStyle.space),
              TMailButtonWidget.fromIcon(
                key: const ValueKey(UiKeys.sendOnBehalfButton),
                icon: imagePaths.icUser,
                borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
                padding: TabletBottomBarComposerWidgetStyle.iconPadding,
                iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
                iconColor: isSendingOnBehalf
                  ? TabletBottomBarComposerWidgetStyle.selectedIconColor
                  : TabletBottomBarComposerWidgetStyle.iconColor,
                tooltipMessage: AppLocalizations.of(context).sendOnBehalf,
                onTapActionCallback: toggleSendOnBehalfAction,
              ),
            ],
            RestrictedDistributionOptionBuilder(
              composerId: composerId,
              builder: (isRestricted, lockReason) => Padding(
                padding: const EdgeInsetsDirectional.only(start: TabletBottomBarComposerWidgetStyle.space),
                child: TMailButtonWidget.fromIcon(
                  key: const Key(UiKeys.composerRestrictedDistributionItem),
                  icon: imagePaths.icLock,
                  borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
                  padding: TabletBottomBarComposerWidgetStyle.iconPadding,
                  iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
                  iconColor: lockReason != null
                    ? TabletBottomBarComposerWidgetStyle.selectedIconColor
                        .withValues(alpha: PopupItemWidgetStyle.disabledOpacity)
                    : isRestricted
                      ? TabletBottomBarComposerWidgetStyle.selectedIconColor
                      : TabletBottomBarComposerWidgetStyle.iconColor,
                  tooltipMessage: lockReason == null
                    ? AppLocalizations.of(context).restrictedDistribution
                    : AppLocalizations.of(context).restrictedDistributionRequiredTooltip,
                  onTapActionCallback: toggleRestrictedDistributionAction,
                ),
              ),
            ),
            const SizedBox(width: TabletBottomBarComposerWidgetStyle.space),
            TMailButtonWidget.fromIcon(
              icon: imagePaths.icSaveToDraft,
              borderRadius: TabletBottomBarComposerWidgetStyle.iconRadius,
              padding: TabletBottomBarComposerWidgetStyle.iconPadding,
              iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
              tooltipMessage: AppLocalizations.of(context).saveAsDraft,
              onTapActionCallback: saveToDraftAction,
            ),
            const SizedBox(width: TabletBottomBarComposerWidgetStyle.sendButtonSpace),
            TMailButtonWidget(
              key: const ValueKey(UiKeys.sendEmailButton),
              text: AppLocalizations.of(context).send,
              icon: imagePaths.icSend,
              iconAlignment: TextDirection.rtl,
              padding: TabletBottomBarComposerWidgetStyle.sendButtonPadding,
              iconSize: TabletBottomBarComposerWidgetStyle.iconSize,
              iconSpace: TabletBottomBarComposerWidgetStyle.sendButtonIconSpace,
              textStyle: TabletBottomBarComposerWidgetStyle.sendButtonTextStyle,
              backgroundColor: TabletBottomBarComposerWidgetStyle.sendButtonBackgroundColor,
              borderRadius: TabletBottomBarComposerWidgetStyle.sendButtonRadius,
              onTapActionCallback: sendMessageAction,
            )
          ]
        ),
      ),
    );
  }
}