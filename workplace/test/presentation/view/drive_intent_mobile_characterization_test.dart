@TestOn('vm')

import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';
import 'package:workplace/presentation/view/drive_intent_skeleton_loader.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';

const _origin = 'https://drive.example.com';
const _intentId = 'pick-1';
final _url = Uri.parse('$_origin/pick');
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

void main() {
  for (final entry in {
    'done': isA<DrivePickOutcomePicked>(),
    'error': _failure(isA<DriveIntentErrorException>()),
    'cancel': isA<DrivePickOutcomeCancelled>(),
  }.entries) {
    testWidgets('${entry.key} closes the picker once', (tester) async {
      final picker = await _openPicker(tester);
      picker.send(entry.key);
      await tester.pumpAndSettle();
      expect(picker.outcomes, [entry.value]);
      expect(find.byType(DriveIntentWebViewModal), findsNothing);

      picker.send('ready');
      picker.send('done');
      await tester.pumpAndSettle();
      expect(picker.controller.scripts, isEmpty);
      expect(picker.outcomes, hasLength(1));
      expect(find.text('Open picker'), findsOneWidget);
    });
  }

  testWidgets('opens the mobile picker and completes the handshake', (tester) async {
    final picker = await _openPicker(tester);
    expect(picker.controller.loadedUrl, _url);
    expect(find.byType(DriveIntentSkeletonLoader), findsOneWidget);
    picker.send('ready');
    expect(picker.controller.scripts, hasLength(1));
    picker.send('readyToUse');
    await tester.pump();
    expect(find.byType(DriveIntentSkeletonLoader), findsNothing);
    expect(picker.outcomes, isEmpty);
  });

  testWidgets('logs a malformed message and keeps the intent open', (tester) async {
    final logger = _CapturingLogger();
    AppLoggerRegistry.instance.registerHandler(logger);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
    final picker = await _openPicker(tester);
    picker.sendRaw('{"type":"intent-$_intentId:done","document":1}');
    await tester.pump();

    expect(logger.records.single.rawMessage, startsWith('driveIntent: failed to parse message:'));
    expect(logger.records.single.level, Level.info);
    expect(picker.outcomes, isEmpty);
    picker.send('ready');
    expect(picker.controller.scripts, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('fails the intent at the default 20-second deadline', (tester) async {
    final picker = await _openPicker(tester, settle: false);
    await tester.pump(const Duration(seconds: 19, milliseconds: 999));
    expect(picker.outcomes, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(picker.outcomes, [_failure(isA<DriveIntentTimeoutException>())]);
    await tester.pumpAndSettle();
  });

  testWidgets('main-frame HTTP failure closes the picker early', (tester) async {
    final picker = await _openPicker(tester);
    picker.httpFailure(isMainFrame: false);
    expect(picker.outcomes, isEmpty);
    picker.httpFailure(isMainFrame: true);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });
}

Matcher _failure(Matcher error) =>
    isA<DrivePickOutcomeFailed>().having((outcome) => outcome.error, 'error', error);

Future<_Picker> _openPicker(WidgetTester tester, {bool settle = true}) async {
  final previousPlatform = InAppWebViewPlatform.instance;
  InAppWebViewPlatform.instance = _StubWebViewPlatform();
  if (previousPlatform != null) {
    addTearDown(() => InAppWebViewPlatform.instance = previousPlatform);
  }
  final picker = _Picker();
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(MaterialApp(
    navigatorKey: navigator,
    home: const Scaffold(body: Text('Open picker')),
  ));
  navigator.currentState!
      .push<DrivePickOutcome>(MaterialPageRoute(builder: (_) => picker.modal))
      .then(picker.outcomes.add);
  await tester.pump();
  final webView = find.byType(InAppWebView, skipOffstage: false);
  picker.params = tester.widget<InAppWebView>(webView).platform.params;
  picker.params.onWebViewCreated!(picker.webViewController);
  if (settle) await tester.pumpAndSettle();
  return picker;
}

class _Picker {
  final controller = _StubController();
  final outcomes = <DrivePickOutcome?>[];
  late final webViewController = InAppWebViewController.fromPlatform(platform: controller);
  late final PlatformInAppWebViewWidgetCreationParams params;
  Widget get modal => DriveIntentWebViewModal(
        intentLoader: () async => WorkplaceIntent(intentId: _intentId, intentUrl: _url, client: _origin),
        filePickerConfig: const WorkplaceFilePickerConfigRequest(
          sharingLink: WorkplaceActionConfigRequest(),
          downloadLink: null,
          theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
        ),
        imageAssets: const DriveIntentImageAssets(driveLogo: _icon, closeIcon: _icon, searchIcon: _icon),
      );

  void send(String action) => sendRaw('{"type":"intent-$_intentId:$action"}');

  void sendRaw(String raw) => controller.handler([raw, _origin]);

  void httpFailure({required bool isMainFrame}) => params.onReceivedHttpError!(
        webViewController,
        WebResourceRequest(url: WebUri.uri(_url), isForMainFrame: isMainFrame),
        WebResourceResponse(statusCode: 500),
      );
}

class _StubWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) => _StubWebView(params);
}

class _StubWebView extends PlatformInAppWebViewWidget {
  _StubWebView(PlatformInAppWebViewWidgetCreationParams params)
      : super.implementation(params);

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      params.controllerFromPlatform!(controller) as T;

  @override
  void dispose() {}
}

class _StubController extends Fake implements PlatformInAppWebViewController {
  late JavaScriptHandlerCallback handler;
  Uri? loadedUrl;
  final scripts = <String>[];

  @override
  void addJavaScriptHandler({required String handlerName, required JavaScriptHandlerCallback callback}) {
    handler = callback;
  }

  @override
  Future<void> loadUrl({required URLRequest urlRequest, Uri? iosAllowingReadAccessTo, WebUri? allowingReadAccessTo}) async {
    loadedUrl = urlRequest.url?.uriValue;
  }

  @override
  Future<void> evaluateJavascript({required String source, ContentWorld? contentWorld}) async {
    scripts.add(source);
  }
}

class _CapturingLogger extends LogHandler {
  final records = <LogRecord>[];

  @override
  void handle(LogRecord record) => records.add(record);
}
