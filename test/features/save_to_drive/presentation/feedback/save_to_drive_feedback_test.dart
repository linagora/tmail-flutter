import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/feedback/save_to_drive_feedback.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

class _RecordingToast extends Fake implements AppToast {
  static const _kinds = {
    #showToastSuccessMessage: 'success',
    #showToastWarningMessage: 'warning',
    #showToastErrorMessage: 'error',
  };

  final messages = <String>[];

  // Records calls by name so the fake skips the wide AppToast signatures.
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final kind = _kinds[invocation.memberName];
    if (kind == null) return super.noSuchMethod(invocation);
    messages.add('$kind:${invocation.positionalArguments[1]}');
  }
}

Future<BuildContext> _pump(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: const [AppLocalizationsDelegate()],
    home: Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }),
  ));
  // The localization delegate loads asynchronously, so the home builds after it.
  await tester.pumpAndSettle();
  return context;
}

void main() {
  late _RecordingToast toast;
  const file = DriveStoredFile(fileId: 'f');

  setUp(() {
    toast = _RecordingToast();
    Get.put<AppToast>(toast);
  });

  tearDown(Get.reset);

  final cases = <({
    String name,
    DriveUploadOutcome? outcome,
    SaveToDriveFailureCause? cause,
    String Function(AppLocalizations)? message,
  })>[
    (
      name: 'shows success for a saved file',
      outcome: const DriveUploadSaved(file),
      cause: null,
      message: (l) => 'success:${l.savedToTwakeDrive}',
    ),
    (
      name: 'shows a warning for a saved file without a reference',
      outcome: const DriveUploadSavedUnreferenced(file),
      cause: null,
      message: (l) => 'warning:${l.savedButOtherDevicesWillNotShowIt}',
    ),
    (
      name: 'shows an error for a blob access failure',
      outcome: null,
      cause: SaveToDriveFailureCause.blobAccess,
      message: (l) => 'error:${l.couldNotGetTheAttachment}',
    ),
    (
      name: 'shows an error when Drive is unreachable',
      outcome: null,
      cause: SaveToDriveFailureCause.unreachable,
      message: (l) => 'error:${l.couldNotReachDrive}',
    ),
    (
      name: 'shows an error when Drive is full',
      outcome: null,
      cause: SaveToDriveFailureCause.driveFull,
      message: (l) => 'error:${l.yourDriveIsFull}',
    ),
    (
      name: 'shows an error when the upload failed',
      outcome: null,
      cause: SaveToDriveFailureCause.uploadFailed,
      message: (l) => 'error:${l.couldNotSaveTheAttachment}',
    ),
    (
      name: 'shows an error when Drive denied access',
      outcome: null,
      cause: SaveToDriveFailureCause.denied,
      message: (l) => 'error:${l.driveAccessDenied}',
    ),
    (
      name: 'shows an error when Save to Drive is not available',
      outcome: null,
      cause: SaveToDriveFailureCause.unavailable,
      message: (l) => 'error:${l.saveToDriveNotAvailable}',
    ),
    (
      name: 'asks to check Drive when the save is not confirmed',
      outcome: const DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout),
      cause: SaveToDriveFailureCause.notConfirmed,
      message: (l) => 'error:${l.couldNotConfirmTheSave}',
    ),
    (
      name: 'shows an error when Drive cancels the headless upload',
      outcome: const DriveUploadNotSaved(DriveNotSavedReason.cancelled),
      cause: SaveToDriveFailureCause.uploadFailed,
      message: (l) => 'error:${l.couldNotSaveTheAttachment}',
    ),
    (
      name: 'shows no toast for a save the user stopped',
      outcome: const DriveUploadNotSaved(DriveNotSavedReason.stopped),
      cause: null,
      message: null,
    ),
  ];

  test('every failure cause has a case above', () {
    final covered = cases.map((scenario) => scenario.cause).whereType<SaveToDriveFailureCause>();
    expect(covered.toSet(), SaveToDriveFailureCause.values.toSet());
  });

  for (final scenario in cases) {
    testWidgets(scenario.name, (tester) async {
      final context = await _pump(tester);
      final l = AppLocalizations.of(context);

      final shown = showSaveOneFeedback(context, outcome: scenario.outcome, cause: scenario.cause);

      final message = scenario.message;
      expect(toast.messages, message == null ? isEmpty : [message(l)]);
      expect(shown, message != null);
    });
  }

  testWidgets('shows no toast without an outcome or a cause', (tester) async {
    final context = await _pump(tester);

    final shown = showSaveOneFeedback(context, outcome: null, cause: null);

    expect(toast.messages, isEmpty);
    expect(shown, isFalse);
  });
}
