import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/style_utils.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile/from_composer_mobile_widget_style.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Read-only "Sent by" line shown under From when a team identity is selected.
class SentByComposerWidget extends StatelessWidget {
  final EmailAddress sender;
  final ImagePaths imagePaths;
  final VoidCallback onSendAnonymously;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const SentByComposerWidget({
    super.key,
    required this.sender,
    required this.imagePaths,
    required this.onSendAnonymously,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final appLocalizations = AppLocalizations.of(context);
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
            style: FromComposerMobileWidgetStyle.prefixTextStyle,
          ),
          const SizedBox(width: FromComposerMobileWidgetStyle.space),
          Expanded(
            child: Text(
              sender.asFullString(),
              maxLines: 1,
              softWrap: false,
              overflow: CommonTextStyle.defaultTextOverFlow,
              style: FromComposerMobileWidgetStyle.buttonSubTitleTextStyle,
            ),
          ),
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
