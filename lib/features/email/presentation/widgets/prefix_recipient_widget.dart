import 'package:flutter/material.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/prefix_email_address_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/styles/email_recipient_line_styles.dart';

class PrefixRecipientWidget extends StatelessWidget {
  final PrefixEmailAddress prefixEmailAddress;
  final EdgeInsetsGeometry? padding;
  final bool isMobileResponsive;

  const PrefixRecipientWidget({
    super.key,
    required this.prefixEmailAddress,
    this.isMobileResponsive = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final bodyWidget = Text(
      '${prefixEmailAddress.asName(context)}:',
      style: EmailRecipientLineStyles.labelTextStyle(isMobileResponsive: isMobileResponsive),
    );

    if (padding != null) {
      return Padding(padding: padding!, child: bodyWidget);
    } else {
      return bodyWidget;
    }
  }
}