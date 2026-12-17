import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/delegated_send_mode_provider.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_send_as_provider.dart';

typedef DelegatedSendModeWidgetBuilder = Widget Function(BuildContext context, DelegatedSendMode? mode);

/// Hands the send mode to the composer, which needs it outside the widget tree to build every request.
class DelegatedSendModeListener extends ConsumerStatefulWidget {
  final ActiveAccount? mailbox;
  final ValueChanged<DelegatedSendMode> onSendMode;
  final Widget child;

  const DelegatedSendModeListener({super.key, required this.mailbox, required this.onSendMode, required this.child});

  @override
  ConsumerState<DelegatedSendModeListener> createState() => _DelegatedSendModeListenerState();
}

class _DelegatedSendModeListenerState extends ConsumerState<DelegatedSendModeListener> {
  // Fires at once too, so a composer opened after another one gets the rule that one already read.
  @override
  void initState() {
    super.initState();
    final mailbox = widget.mailbox;
    if (mailbox == null) return;
    // Another widget, like the Viewing banner, may keep an old rule alive: read the owner's rule again for each composer.
    // ref.invalidate looks the scope up as a dependency, which initState forbids.
    ProviderScope.containerOf(context, listen: false).invalidate(delegatedSendAsProvider(mailbox));
    ref.listenManual(
      delegatedSendModeProvider(mailbox),
      (_, mode) => widget.onSendMode(mode),
      fireImmediately: true,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Runs [builder] with the send mode of [mailbox], null outside a delegated one, in an [Obx] for the composer's
/// other Rx fields the builder reads.
class ComposerSendModeBuilder extends ConsumerWidget {
  final ActiveAccount? mailbox;
  final DelegatedSendModeWidgetBuilder builder;

  const ComposerSendModeBuilder({super.key, required this.mailbox, required this.builder});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mailbox = this.mailbox;
    final mode = mailbox == null ? null : ref.watch(delegatedSendModeProvider(mailbox));
    return Obx(() => builder(context, mode));
  }
}
