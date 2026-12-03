import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:workplace/data/model/workplace_enums.dart';

part 'save_to_drive_support_notifier.g.dart';

typedef SaveToDriveSupport = Set<WorkplaceAction>;

@Riverpod(keepAlive: true)
class SaveToDriveSupportNotifier extends _$SaveToDriveSupportNotifier {
  @override
  SaveToDriveSupport build() {
    // Support belongs to the Drive platform, so a new FQDN starts clean.
    ref.watch(workplaceFqdnProvider);
    return const {};
  }

  void markUnsupported(WorkplaceAction action) {
    if (state.contains(action)) return;
    state = {...state, action};
  }
}
