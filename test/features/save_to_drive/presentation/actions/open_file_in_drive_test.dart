import 'dart:async';

import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/actions/open_file_in_drive.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_app_root_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

class _RecordingToast extends Fake implements AppToast {
  final messages = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #showToastErrorMessage) {
      return super.noSuchMethod(invocation);
    }
    messages.add(invocation.positionalArguments[1] as String);
  }
}

void main() {
  final platformUrl = Uri.parse('https://user.example.com');
  late _RecordingToast toast;

  setUp(() {
    toast = _RecordingToast();
    Get.put<AppToast>(toast);
  });

  tearDown(Get.reset);

  Future<void> pumpOpenButton(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: const [AppLocalizationsDelegate()],
        home: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => openFileInDrive(ref, platformUrl, 'file-1'),
            child: const Text('See in Drive'),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('with Drive discovered', () {
    const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
    late List<String> launchedUrls;
    late bool launchResult;

    setUp(() {
      launchedUrls = [];
      launchResult = true;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(urlLauncherChannel, (call) async {
        if (call.method != 'launch') throw MissingPluginException();
        final arguments = call.arguments as Map<Object?, Object?>;
        launchedUrls.add(arguments['url'] as String);
        return launchResult;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(urlLauncherChannel, null));
    });

    Future<void> tapSeeInDrive(WidgetTester tester) async {
      final container = ProviderContainer.test(overrides: [
        driveAppRootProvider(platformUrl).overrideWith(
          (ref) => Future.value(Uri.parse('https://drive.example.com')),
        ),
      ]);
      await pumpOpenButton(tester, container);
      await tester.tap(find.text('See in Drive'));
      await tester.pumpAndSettle();
    }

    testWidgets('opens the file in the discovered Drive app', (tester) async {
      await tapSeeInDrive(tester);

      expect(launchedUrls, ['https://drive.example.com/#/file/file-1']);
      expect(toast.messages, isEmpty);
    });

    testWidgets('a link the platform does not open shows an error toast', (tester) async {
      launchResult = false;
      await tapSeeInDrive(tester);

      expect(launchedUrls, hasLength(1));
      expect(toast.messages, ["This link can't be opened"]);
    });
  });

  testWidgets('a discovery failure shows an error toast while the chip is mounted', (tester) async {
    final discovery = Completer<Uri>();
    final container = ProviderContainer.test(overrides: [
      driveAppRootProvider(platformUrl).overrideWith((ref) => discovery.future),
    ]);
    await pumpOpenButton(tester, container);

    await tester.tap(find.text('See in Drive'));
    discovery.completeError(StateError('discovery failed'));
    await tester.pump();

    expect(toast.messages, ["This link can't be opened"]);
  });

  testWidgets('a failure after the chip is gone still lets the next tap retry', (tester) async {
    final discovery = Completer<Uri>();
    var builds = 0;
    final container = ProviderContainer.test(overrides: [
      driveAppRootProvider(platformUrl).overrideWith((ref) {
        builds++;
        return builds == 1 ? discovery.future : Future.value(platformUrl);
      }),
    ]);
    await pumpOpenButton(tester, container);

    await tester.tap(find.text('See in Drive'));
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SizedBox()));
    discovery.completeError(StateError('discovery failed'));
    await tester.pump();

    expect(toast.messages, isEmpty);
    await expectLater(
      container.read(driveAppRootProvider(platformUrl).future),
      completion(platformUrl),
    );
  });
}
