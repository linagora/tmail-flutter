import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';

/// How I send from a delegated mailbox: what its owner lets me do, what I chose, and my name for `Sender`.
class DelegatedSendMode with EquatableMixin {
  final DelegateSendRight right;
  final bool isOnBehalfChosen;
  final EmailAddress writer;

  const DelegatedSendMode({required this.right, required this.isOnBehalfChosen, required this.writer});

  bool get isSendingOnBehalf => switch (right) {
        DelegateSendRight.onBehalfOnly => true,
        DelegateSendRight.choosable => isOnBehalfChosen,
        DelegateSendRight.asOwner || DelegateSendRight.pending => false,
      };

  bool get canChooseSendOnBehalf => right == DelegateSendRight.choosable;

  /// On behalf because I picked it, so I can undo it: the only "Sent by" that is not locked.
  bool get isOnBehalfPickedByMe => canChooseSendOnBehalf && isOnBehalfChosen;

  bool get isPending => right == DelegateSendRight.pending;

  /// A read that failed or never ended: only on the owner's behalf, which the server always accepts.
  DelegatedSendMode get onBehalfOnly =>
      DelegatedSendMode(right: DelegateSendRight.onBehalfOnly, isOnBehalfChosen: isOnBehalfChosen, writer: writer);

  /// What the Sent by row shows: while the rule loads, the on-behalf send that Send falls back to if it never comes.
  DelegatedSendMode get shown => isPending ? onBehalfOnly : this;

  @override
  List<Object?> get props => [right, isOnBehalfChosen, writer];
}
