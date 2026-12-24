import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/platform/ios_background_task.dart';

final iosBackgroundTaskProvider =
    Provider<IosBackgroundTask>((ref) => const IosBackgroundTask());
