import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/utils/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_app_root_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:workplace/data/utils/drive_app_url_resolver.dart';

Future<void> openFileInDrive(WidgetRef ref, Uri platformUrl, String fileId) async {
  final provider = driveAppRootProvider(platformUrl);
  // The chip may be gone when discovery fails.
  final context = ref.context;
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final root = await ref.read(provider.future);
    final uri = DriveAppUrlResolver.fileUrl(root, fileId);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) throw StateError('Drive link did not open');
  } catch (e) {
    logWarning('openFileInDrive: failed: ${e.runtimeType}');
    container.invalidate(provider);
    if (context.mounted) {
      Get.find<AppToast>().showToastErrorMessage(
        context,
        AppLocalizations.of(context).linkCannotBeOpened,
      );
    }
  }
}
