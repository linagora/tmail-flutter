import 'package:flutter/widgets.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

typedef AccountSwitcherAvatarBuilder = Widget Function(String emailAddress, String? contactName);
typedef AccountSwitcherContactNameReader = String? Function(String emailAddress);

/// Account menu sections from the session. Each mailbox shows its owner's contact name
/// with the address below, or the address alone when [contactNameFor] finds no name.
List<LinagoraAccountSection<AccountId>> buildAccountSwitcherSections({
  required Session session,
  required AppLocalizations l10n,
  required AccountSwitcherAvatarBuilder avatarFor,
  required AccountSwitcherContactNameReader contactNameFor,
}) {
  final ownAddress = session.getOwnEmailAddressOrEmpty();
  return [
    LinagoraAccountSection(
      title: l10n.yourMailbox,
      items: [_accountItem(session.accountId, ownAddress, avatarFor, contactNameFor)],
    ),
    LinagoraAccountSection(
      title: l10n.delegatedToYou,
      items: [
        for (final entry in session.delegatedAccounts)
          _accountItem(entry.key, entry.value.name.value, avatarFor, contactNameFor),
      ],
    ),
  ];
}

LinagoraAccountItem<AccountId> _accountItem(
  AccountId accountId,
  String ownerAddress,
  AccountSwitcherAvatarBuilder avatarFor,
  AccountSwitcherContactNameReader contactNameFor,
) {
  final contactName = contactNameFor(ownerAddress);
  return LinagoraAccountItem(
    id: accountId,
    name: contactName ?? ownerAddress,
    email: contactName == null ? null : ownerAddress,
    avatar: avatarFor(ownerAddress, contactName),
  );
}
