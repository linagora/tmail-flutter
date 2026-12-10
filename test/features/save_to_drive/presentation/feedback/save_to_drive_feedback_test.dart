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
  final messages = <String>[];

  @override
  void showToastSuccessMessage(
    BuildContext context,
    String message, {
    Color? leadingSVGIconColor,
    String? leadingSVGIcon,
    Duration? duration,
  }) {
    messages.add('success:$message');
  }

  @override
  void showToastWarningMessage(
    BuildContext context,
    String message, {
    Color? leadingSVGIconColor,
    String? leadingSVGIcon,
    Duration? duration,
  }) {
    messages.add('warning:$message');
  }

  @override
  void showToastErrorMessage(
    BuildContext context,
    String message, {
    Color? leadingSVGIconColor,
    String? leadingSVGIcon,
    Duration? duration,
  }) {
    messages.add('error:$message');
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
    String Function(AppLocalizations) message,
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
  ];

  for (final scenario in cases) {
    testWidgets(scenario.name, (tester) async {
      final context = await _pump(tester);
      final l = AppLocalizations.of(context);

      showSaveOneFeedback(context, outcome: scenario.outcome, cause: scenario.cause);

      expect(toast.messages, [scenario.message(l)]);
    });
  }

  testWidgets('shows no toast without an outcome or a cause', (tester) async {
    final context = await _pump(tester);

    showSaveOneFeedback(context, outcome: null, cause: null);

    expect(toast.messages, isEmpty);
  });
}
