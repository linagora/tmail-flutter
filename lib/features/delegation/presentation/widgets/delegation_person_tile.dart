import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/account_switcher_avatar.dart';

/// Person row of a delegation list or dialog: the name of my contact with the address below,
/// or the address alone when no contact has it.
class DelegationPersonTile extends ConsumerWidget {
  final Session session;
  final String emailAddress;
  final LinagoraPersonTileAction? action;

  /// Before the [action], such as a control for this person.
  final Widget? trailing;

  /// Under the address, such as what the person may do.
  final String? detail;

  const DelegationPersonTile({
    super.key,
    required this.session,
    required this.emailAddress,
    this.action,
    this.trailing,
    this.detail,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contactName = ref.watch(contactNameProvider(session, emailAddress)).value;
    final subtitleLines = [if (contactName != null) emailAddress, ?detail];
    return LinagoraPersonTile(
      name: contactName ?? emailAddress,
      subtitle: subtitleLines.isEmpty ? null : subtitleLines.join('\n'),
      subtitleMaxLines: detail == null ? 2 : 3,
      avatar: accountSwitcherAvatar(emailAddress, 40, name: contactName),
      action: action,
      trailing: trailing,
    );
  }
}
