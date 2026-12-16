import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/email/presentation/styles/email_recipient_line_styles.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_sender_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Shows `Sender` when it differs from `From`: the writer of a team mailbox email, a mailing list, or a delegate.
class EmailSentByLine extends StatelessWidget {
  final Email? email;
  final Set<EmailAddress>? from;
  final OnOpenEmailAddressDetailAction? openEmailAddressDetailAction;
  final bool isMobileResponsive;

  const EmailSentByLine({
    super.key,
    required this.email,
    required this.from,
    this.isMobileResponsive = false,
    this.openEmailAddressDetailAction,
  });

  @override
  Widget build(BuildContext context) {
    final sender = email?.onBehalfSenderOf(from);
    if (sender == null) return const SizedBox.shrink();

    final appLocalizations = AppLocalizations.of(context);
    // Same label and address layout as the To line below, so both align.
    return Row(
      key: const Key(UiKeys.emailSentByLine),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EmailRecipientLineStyles.labelPadding,
          child: Text(
            '${appLocalizations.sentBy}:',
            style: EmailRecipientLineStyles.labelTextStyle(isMobileResponsive: isMobileResponsive),
          ),
        ),
        Flexible(
          child: TMailButtonWidget.fromText(
            text: sender.asFullString(),
            textStyle: EmailRecipientLineStyles.addressTextStyle(isMobileResponsive: isMobileResponsive),
            padding: EmailRecipientLineStyles.addressPadding,
            backgroundColor: Colors.transparent,
            maxLines: 1,
            textOverflow: TextOverflow.ellipsis,
            onTapActionCallback: () => openEmailAddressDetailAction?.call(context, sender),
          ),
        ),
      ],
    );
  }
}
