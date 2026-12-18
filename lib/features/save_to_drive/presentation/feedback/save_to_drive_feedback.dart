import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/pill_toast.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

String saveToDriveCauseText(AppLocalizations l, SaveToDriveFailureCause cause) =>
    switch (cause) {
      SaveToDriveFailureCause.blobAccess => l.couldNotGetTheAttachment,
      SaveToDriveFailureCause.unreachable => l.couldNotReachDrive,
      SaveToDriveFailureCause.uploadFailed => l.couldNotSaveTheAttachment,
      SaveToDriveFailureCause.driveFull => l.yourDriveIsFull,
      SaveToDriveFailureCause.denied => l.driveAccessDenied,
      SaveToDriveFailureCause.unavailable => l.saveToDriveNotAvailable,
      SaveToDriveFailureCause.notConfirmed => l.couldNotConfirmTheSave,
    };

enum _Tone { success, warning, error }

/// One toast per save: success, the unreferenced warning, or the failure cause.
/// With [onOrganize], any of them carries the Organize pill. False when there was nothing to say.
bool showSaveOneFeedback(
  BuildContext context, {
  DriveUploadOutcome? outcome,
  SaveToDriveFailureCause? cause,
  VoidCallback? onOrganize,
}) {
  final l = AppLocalizations.of(context);
  final (String, _Tone)? shown = switch (outcome) {
    DriveUploadSaved() => (l.savedToTwakeDrive, _Tone.success),
    DriveUploadSavedUnreferenced() => (l.savedButOtherDevicesWillNotShowIt, _Tone.warning),
    _ => cause == null ? null : (saveToDriveCauseText(l, cause), _Tone.error),
  };
  if (shown == null) return false;
  final (message, tone) = shown;
  if (onOrganize != null) {
    _showOrganizeToast(context, message, _styleOf(tone), onOrganize);
  } else {
    final toast = Get.find<AppToast>();
    switch (tone) {
      case _Tone.success:
        toast.showToastSuccessMessage(context, message);
      case _Tone.warning:
        toast.showToastWarningMessage(context, message);
      case _Tone.error:
        toast.showToastErrorMessage(context, message);
    }
  }
  return true;
}

(Color, String) _styleOf(_Tone tone) {
  final images = Get.find<ImagePaths>();
  return switch (tone) {
    _Tone.success => (AppColor.toastSuccessBackgroundColor, images.icToastSuccessMessage),
    _Tone.warning => (AppColor.toastWarningBackgroundColor, images.icInfoCircleOutline),
    _Tone.error => (AppColor.toastErrorBackgroundColor, images.icNotConnection),
  };
}

void _showOrganizeToast(
  BuildContext context,
  String message,
  (Color, String) style,
  VoidCallback onOrganize,
) {
  showPillToast(
    context,
    PillToastContent(
      message: message,
      pillLabel: AppLocalizations.of(context).organize,
      onPillClick: onOrganize,
      backgroundColor: style.$1,
      leadingSvgIcon: style.$2,
    ),
  );
}

/// "Moved to <folder>" after Organize; the plain text when Drive sent no path.
void showMovedFeedback(BuildContext context, String? path) {
  final l = AppLocalizations.of(context);
  final folder = path == null ? null : _folderOf(path);
  Get.find<AppToast>().showToastSuccessMessage(
    context,
    folder == null ? l.movedToDrive : l.movedTo(folder),
  );
}

void showOrganizeFailed(BuildContext context, VoidCallback onRetry) {
  final l = AppLocalizations.of(context);
  Get.find<AppToast>().showToastMessage(
    context,
    l.couldNotOpenOrganize,
    backgroundColor: AppColor.toastErrorBackgroundColor,
    textColor: Colors.white,
    actionName: l.retry,
    onActionClick: onRetry,
  );
}

String? _folderOf(String filePath) {
  final cut = filePath.lastIndexOf('/');
  return cut > 0 ? filePath.substring(0, cut) : null;
}
