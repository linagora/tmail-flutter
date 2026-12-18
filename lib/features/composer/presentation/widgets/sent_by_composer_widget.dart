import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/style_utils.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile/from_composer_mobile_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/recipient_composer_widget_style.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Read-only "Sent by" line shown under From for a team identity, or when I send on the owner's behalf.
class SentByComposerWidget extends StatelessWidget {
  final EmailAddress sender;
  final ImagePaths imagePaths;
  /// Null when the line cannot be hidden, as when I send on the owner's behalf.
  final VoidCallback? onSendAnonymously;
  /// Shows a lock: the line is set by the team or by the owner, not by me.
  final bool isLocked;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const SentByComposerWidget({
    super.key,
    required this.sender,
    required this.imagePaths,
    this.onSendAnonymously,
    this.isLocked = true,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final appLocalizations = AppLocalizations.of(context);
    final onSendAnonymously = this.onSendAnonymously;
    // Same label and address text as the To row, so every header row reads alike.
    return Container(
      key: const Key(UiKeys.composerSentByRow),
      decoration: const BoxDecoration(border: FromComposerMobileWidgetStyle.border),
      padding: padding,
      margin: margin,
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Text(
            '${appLocalizations.sentBy}:',
            style: RecipientComposerWidgetStyle.prefixLabelTextStyle,
          ),
          const SizedBox(width: RecipientComposerWidgetStyle.space),
          if (isLocked)
            const Padding(
              key: Key(UiKeys.composerSentByLockIcon),
              padding: EdgeInsetsDirectional.only(end: 4),
              child: Icon(Icons.lock_outline, size: 14, color: AppColor.steelGrayA540),
            ),
          Expanded(
            // The lock is drawn only: screen readers hear the address as read-only instead.
            child: Semantics(
              readOnly: isLocked,
              child: Text(
                sender.emailAddress,
                maxLines: 1,
                softWrap: false,
                overflow: CommonTextStyle.defaultTextOverFlow,
                style: RecipientComposerWidgetStyle.inputTextStyle,
              ),
            ),
          ),
          if (onSendAnonymously != null)
            TMailButtonWidget.fromIcon(
              key: const Key(UiKeys.composerSentByHideButton),
              icon: imagePaths.icClose,
              iconSize: 20,
              iconColor: AppColor.steelGrayA540,
              backgroundColor: Colors.transparent,
              tooltipMessage: appLocalizations.sendAnonymously,
              onTapActionCallback: onSendAnonymously,
            ),
        ],
      ),
    );
  }
}
