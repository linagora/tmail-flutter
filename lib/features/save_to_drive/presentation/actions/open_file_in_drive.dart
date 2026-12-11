import 'package:core/utils/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_app_root_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:workplace/data/utils/drive_app_url_resolver.dart';

Future<void> openFileInDrive(WidgetRef ref, Uri platformUrl, String fileId) async {
  final provider = driveAppRootProvider(platformUrl);
  // Taken before the awaits: the chip may be gone when the discovery fails.
  final container = ProviderScope.containerOf(ref.context, listen: false);
  try {
    final root = await ref.read(provider.future);
    final uri = DriveAppUrlResolver.fileUrl(root, fileId);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) throw StateError('Drive link did not open');
  } catch (e) {
    logError('openFileInDrive: failed', exception: e);
    container.invalidate(provider);
  }
}
