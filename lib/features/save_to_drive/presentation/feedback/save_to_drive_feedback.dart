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

/// One toast per save: success, the unreferenced warning, or the failure cause.
/// With [onOrganize], the success and warning toasts carry the Organize pill.
void showSaveOneFeedback(
  BuildContext context, {
  DriveUploadOutcome? outcome,
  SaveToDriveFailureCause? cause,
  VoidCallback? onOrganize,
}) {
  final l = AppLocalizations.of(context);
  final toast = Get.find<AppToast>();
  if (outcome is DriveUploadSaved) {
    if (onOrganize != null) {
      _showOrganizeToast(
        context,
        l.savedToTwakeDrive,
        (AppColor.toastSuccessBackgroundColor, Get.find<ImagePaths>().icToastSuccessMessage),
        onOrganize,
      );
    } else {
      toast.showToastSuccessMessage(context, l.savedToTwakeDrive);
    }
  } else if (outcome is DriveUploadSavedUnreferenced) {
    if (onOrganize != null) {
      _showOrganizeToast(
        context,
        l.savedButOtherDevicesWillNotShowIt,
        (AppColor.toastWarningBackgroundColor, Get.find<ImagePaths>().icInfoCircleOutline),
        onOrganize,
      );
    } else {
      toast.showToastWarningMessage(context, l.savedButOtherDevicesWillNotShowIt);
    }
  } else if (cause != null) {
    toast.showToastErrorMessage(context, saveToDriveCauseText(l, cause));
  }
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
