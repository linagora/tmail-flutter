import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/feedback/save_to_drive_feedback.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/email_save_queue.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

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

void main() {
  final l = AppLocalizations();
  final scenarios = <(String, SaveRunSummary, String)>[
    (
      'all saved',
      const SaveRunSummary(saved: 2, savedUnreferenced: 0, notSaved: 0,
          notConfirmed: 0, cause: null, userStop: false, stopped: false),
      'success:${l.savedToTwakeDrive}',
    ),
    (
      'partial save with a cause',
      const SaveRunSummary(saved: 2, savedUnreferenced: 0, notSaved: 1,
          notConfirmed: 1, cause: SaveToDriveFailureCause.driveFull, userStop: false, stopped: true),
      'warning:${l.saveRunSaved(2)}, ${l.saveRunNotSaved(1)}, ${l.saveRunNotConfirmed(1)}. ${l.yourDriveIsFull}',
    ),
    (
      'none saved with a cause',
      const SaveRunSummary(saved: 0, savedUnreferenced: 0, notSaved: 2,
          notConfirmed: 0, cause: SaveToDriveFailureCause.denied, userStop: false, stopped: false),
      'error:${l.driveAccessDenied}',
    ),
    (
      'no files saved before a fatal stop',
      const SaveRunSummary(saved: 0, savedUnreferenced: 0, notSaved: 3,
          notConfirmed: 1, cause: SaveToDriveFailureCause.driveFull, userStop: false, stopped: true),
      'warning:${l.saveRunNotSaved(3)}, ${l.saveRunNotConfirmed(1)}. ${l.yourDriveIsFull}',
    ),
    (
      'user stop with counts only',
      const SaveRunSummary(saved: 1, savedUnreferenced: 0, notSaved: 2,
          notConfirmed: 0, cause: null, userStop: true, stopped: false),
      'warning:${l.saveRunSaved(1)}, ${l.saveRunNotSaved(2)}',
    ),
    (
      'a user stop after every file saved',
      const SaveRunSummary(saved: 2, savedUnreferenced: 0, notSaved: 0,
          notConfirmed: 0, cause: null, userStop: true, stopped: false),
      'warning:${l.saveRunSaved(2)}',
    ),
    (
      'saved unreferenced',
      const SaveRunSummary(saved: 2, savedUnreferenced: 1, notSaved: 0,
          notConfirmed: 0, cause: null, userStop: false, stopped: false),
      'warning:${l.savedToTwakeDrive}. ${l.otherDevicesWillNotShowSaved(1)}',
    ),
    (
      'several saved unreferenced',
      const SaveRunSummary(saved: 2, savedUnreferenced: 2, notSaved: 0,
          notConfirmed: 0, cause: null, userStop: false, stopped: false),
      'warning:${l.savedToTwakeDrive}. ${l.otherDevicesWillNotShowSaved(2)}',
    ),
    (
      'a failure with a cause next to an unreferenced save',
      const SaveRunSummary(saved: 1, savedUnreferenced: 1, notSaved: 1,
          notConfirmed: 0, cause: SaveToDriveFailureCause.uploadFailed, userStop: false, stopped: false),
      'warning:${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.couldNotSaveTheAttachment}. '
          '${l.otherDevicesWillNotShowSaved(1)}',
    ),
    (
      'a user stop after an unreferenced save',
      const SaveRunSummary(saved: 1, savedUnreferenced: 1, notSaved: 1,
          notConfirmed: 0, cause: null, userStop: true, stopped: false),
      'warning:${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.otherDevicesWillNotShowSaved(1)}',
    ),
  ];

  late _RecordingToast toast;

  setUp(() {
    toast = _RecordingToast();
    Get.put<AppToast>(toast);
    Get.put(ImagePaths());
    Get.put(ResponsiveUtils());
  });
  tearDown(Get.reset);

  for (final (description, summary, message) in scenarios) {
    testWidgets('shows $description', (tester) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [AppLocalizationsDelegate()],
        home: Builder(builder: (context) => TextButton(
          onPressed: () => showSaveRunFeedback(context, summary),
          child: const Text('Show feedback'),
        )),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show feedback'));
      await tester.pumpAndSettle();

      expect(toast.messages, [message]);
    });
  }

  // The pill toast is not an AppToast call, so only its color tells the kind.
  const colorOf = {
    'success': AppColor.toastSuccessBackgroundColor,
    'warning': AppColor.toastWarningBackgroundColor,
    'error': AppColor.toastErrorBackgroundColor,
  };

  for (final (description, summary, message) in scenarios) {
    testWidgets('shows $description with the Organize pill', (tester) async {
      final cut = message.indexOf(':');
      final kind = message.substring(0, cut);
      final text = message.substring(cut + 1);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [AppLocalizationsDelegate()],
        home: Builder(builder: (context) => TextButton(
          onPressed: () => showSaveRunFeedback(context, summary, onOrganize: () {}),
          child: const Text('Show feedback'),
        )),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show feedback'));
      await tester.pump();

      final box = tester.widget<Container>(find.ancestor(
        of: find.text(text),
        matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration),
      ).first);
      expect((box.decoration! as BoxDecoration).color, colorOf[kind]);
      expect(find.widgetWithText(OutlinedButton, l.organize), findsOneWidget);
      expect(toast.messages, isEmpty);
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
