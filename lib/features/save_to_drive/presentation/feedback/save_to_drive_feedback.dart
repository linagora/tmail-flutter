import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter/widgets.dart';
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
void showSaveOneFeedback(
  BuildContext context, {
  DriveUploadOutcome? outcome,
  SaveToDriveFailureCause? cause,
}) {
  final l = AppLocalizations.of(context);
  final toast = Get.find<AppToast>();
  if (outcome is DriveUploadSaved) {
    toast.showToastSuccessMessage(context, l.savedToTwakeDrive);
  } else if (outcome is DriveUploadSavedUnreferenced) {
    toast.showToastWarningMessage(context, l.savedButOtherDevicesWillNotShowIt);
  } else if (cause != null) {
    toast.showToastErrorMessage(context, saveToDriveCauseText(l, cause));
  }
}
