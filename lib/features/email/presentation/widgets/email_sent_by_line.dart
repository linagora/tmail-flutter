import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_sender_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Shows `Sender` when it differs from `From`: the writer of a team mailbox email, a mailing list, or a delegate.
class EmailSentByLine extends StatelessWidget {
  final Email? email;
  final Set<EmailAddress>? from;
  final OnOpenEmailAddressDetailAction? openEmailAddressDetailAction;

  const EmailSentByLine({
    super.key,
    required this.email,
    required this.from,
    this.openEmailAddressDetailAction,
  });

  @override
  Widget build(BuildContext context) {
    final sender = email?.onBehalfSenderOf(from);
    if (sender == null) return const SizedBox.shrink();

    return InkWell(
      key: const Key(UiKeys.emailSentByLine),
      onTap: () => openEmailAddressDetailAction?.call(context, sender),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 4),
        child: Text(
          '${AppLocalizations.of(context).sentBy}: ${sender.asFullString()}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ThemeUtils.textStyleInter400.copyWith(
            fontSize: 14,
            color: AppColor.gray6D7885,
          ),
        ),
      ),
    );
  }
}
