import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';

part 'drive_email_shown_provider.g.dart';

/// Marks an email as shown while a chip watches it, so its results are not evicted.
@riverpod
void driveEmailShown(Ref ref, String emailKey) {
  final store = ref.read(saveToDriveResultsProvider.notifier);
  store.show(emailKey);
  ref.onDispose(() => store.hide(emailKey));
}
