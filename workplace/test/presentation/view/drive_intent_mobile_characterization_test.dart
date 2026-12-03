@TestOn('vm')

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_intent_modal_dismiss.dart';
import 'package:workplace/presentation/model/drive_intent_outcome.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';
import 'package:workplace/presentation/view/drive_intent_skeleton_loader.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal_shell.dart';

const _origin = 'https://drive.example.com';
const _intentId = 'pick-1';
final _url = Uri.parse('$_origin/pick');
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

void main() {
  for (final entry in {
    'done': isA<DriveIntentOutcomeDone>(),
    'error': _failure(isA<DriveIntentErrorException>()),
    'cancel': isA<DriveIntentOutcomeCancelled>(),
  }.entries) {
    testWidgets('${entry.key} closes the picker once', (tester) async {
      final picker = await _openPicker(tester);
      await picker.send(entry.key);
      await tester.pumpAndSettle();
      expect(picker.outcomes, [entry.value]);
      expect(find.byType(DriveIntentWebViewModal), findsNothing);

      await picker.send('ready');
      await picker.send('done');
      await tester.pumpAndSettle();
      expect(DriveIntentMessageRouter.instance.routeCount, 0);
      expect(picker.controller.scripts, isEmpty);
      expect(picker.outcomes, hasLength(1));
      expect(find.text('Open picker'), findsOneWidget);
    });
  }

  testWidgets('opens the mobile picker and completes the handshake', (tester) async {
    final picker = await _openPicker(tester);
    expect(picker.controller.loadedUrl, _url);
    expect(find.byType(DriveIntentSkeletonLoader), findsOneWidget);
    await picker.send('ready');
    await tester.pump();
    expect(picker.controller.scripts, hasLength(1));
    await picker.send('readyToUse');
    await tester.pump();
    expect(find.byType(DriveIntentSkeletonLoader), findsNothing);
    expect(picker.outcomes, isEmpty);
  });

  testWidgets('drops an unparsable message and still acknowledges ready', (tester) async {
    final picker = await _openPicker(tester);
    await picker.sendRaw('not json');
    await tester.pump();

    expect(picker.outcomes, isEmpty);
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);
    await picker.send('ready');
    await tester.pump();
    expect(picker.controller.scripts, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('closes the picker once with the raw scalar document', (tester) async {
    final picker = await _openPicker(tester);
    await picker.sendRaw('{"type":"intent-$_intentId:done","document":1}');
    await tester.pumpAndSettle();

    expect(picker.outcomes, [const DriveIntentOutcomeDone(1)]);
    expect(find.byType(DriveIntentWebViewModal), findsNothing);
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
  _pickerGroups();
}

void _pickerGroups() {
  _closeTests();
  _dismissModeTests();
  _originTests();
  _navigationTests();
}

void _closeTests() {
  testWidgets('a lost renderer closes the picker even with the cross hidden', (tester) async {
    final picker = await _openPicker(tester);
    await picker.send('readyToUse');
    await picker.send('hideCross');
    await tester.pump();
    picker.params.onWebContentProcessDidTerminate!(picker.webViewController);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('finishing under another dialog closes only its own route', (tester) async {
    final picker = await _openPicker(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final upper = navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Text('Upper')),
    );
    await tester.pumpAndSettle();
    await picker.send('cancel');
    await tester.pumpAndSettle();
    expect(picker.outcomes, [isA<DriveIntentOutcomeCancelled>()]);
    expect(find.text('Upper'), findsOneWidget);
    navigator.pop();
    await upper;
  });
}

void _originTests() {
  testWidgets('drops messages while the page is off the intent origin', (tester) async {
    final picker = await _openPicker(tester);
    picker.controller.currentUrl = Uri.parse('https://other.example/');
    await picker.send('ready');
    await tester.pump();

    expect(picker.controller.scripts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failed listener setup closes the picker at once', (tester) async {
    final picker = await _openPicker(tester, failListener: true);
    await tester.pumpAndSettle();

    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('drops a ready from a frame inside the Drive page', (tester) async {
    final picker = await _openPicker(tester);
    await picker.sendRaw('{"type":"intent-$_intentId:ready"}', isMainFrame: false);
    await tester.pump();

    expect(picker.controller.scripts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('drops a ready stamped with another origin', (tester) async {
    final picker = await _openPicker(tester);
    await picker.sendRaw(
      '{"type":"intent-$_intentId:ready"}',
      origin: 'https://other.example',
    );
    await tester.pump();

    expect(picker.controller.scripts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void _navigationTests() {
  testWidgets('a main-frame navigation off the intent origin closes the picker after ready', (tester) async {
    final picker = await _openPicker(tester);
    await picker.send('readyToUse');
    await tester.pump();

    final policy = await picker.navigate(Uri.parse('https://other.example/'));
    await tester.pumpAndSettle();

    expect(policy, NavigationActionPolicy.CANCEL);
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('a sub-frame navigation or one on the intent origin is allowed', (tester) async {
    final picker = await _openPicker(tester);
    await picker.send('readyToUse');

    expect(
      await picker.navigate(Uri.parse('https://other.example/'), isMainFrame: false),
      NavigationActionPolicy.ALLOW,
    );
    expect(await picker.navigate(Uri.parse('$_origin/next')), NavigationActionPolicy.ALLOW);
    expect(picker.outcomes, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void _dismissModeTests() {
  for (final dismiss in DriveIntentModalDismiss.values) {
    testWidgets('the barrier follows the ${dismiss.name} dismiss mode', (tester) async {
      final picker = await _openPicker(tester, dismiss: dismiss);
      await picker.send('readyToUse');
      await tester.pump();
      final shell = tester.widget<DriveIntentWebViewModalShell>(
        find.byType(DriveIntentWebViewModalShell),
      );

      shell.onBarrierTap!();
      await tester.pumpAndSettle();

      if (dismiss == DriveIntentModalDismiss.closeButtonOnly) {
        expect(picker.outcomes, isEmpty);
        shell.onClose();
        await tester.pumpAndSettle();
      }
      expect(picker.outcomes, [isA<DriveIntentOutcomeCancelled>()]);
    });
  }
}

Matcher _failure(Matcher error) =>
    isA<DriveIntentOutcomeFailed>().having((outcome) => outcome.error, 'error', error);

Future<_Picker> _openPicker(
  WidgetTester tester, {
  bool settle = true,
  DriveIntentModalDismiss dismiss = DriveIntentModalDismiss.barrierOrBack,
  bool failListener = false,
}) async {
  final previousPlatform = InAppWebViewPlatform.instance;
  InAppWebViewPlatform.instance = _StubWebViewPlatform();
  if (previousPlatform != null) {
    addTearDown(() => InAppWebViewPlatform.instance = previousPlatform);
  }
  final picker = _Picker();
  picker.controller.failListener = failListener;
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(MaterialApp(
    navigatorKey: navigator,
    home: const Scaffold(body: Text('Open picker')),
  ));
  navigator.currentState!
      .push<DriveIntentOutcome>(MaterialPageRoute(builder: (_) => picker.modal(dismiss)))
      .then(picker.outcomes.add);
  await tester.pump();
  final webView = find.byType(InAppWebView, skipOffstage: false);
  picker.params = tester.widget<InAppWebView>(webView).platform.params;
  picker.params.onWebViewCreated!(picker.webViewController);
  await tester.pump();
  if (settle) await tester.pumpAndSettle();
  return picker;
}

class _Picker {
  final controller = _StubController();
  final outcomes = <DriveIntentOutcome?>[];
  late final webViewController = InAppWebViewController.fromPlatform(platform: controller);
  late final PlatformInAppWebViewWidgetCreationParams params;
  Widget modal(DriveIntentModalDismiss dismiss) => DriveIntentWebViewModal(
        dismiss: dismiss,
        intentLoader: () async => WorkplaceIntent(intentId: _intentId, intentUrl: _url, client: _origin),
        intentData: (const WorkplaceFilePickerConfigRequest(
          sharingLink: WorkplaceActionConfigRequest(),
          downloadLink: null,
          theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
        )).toJson(),
        imageAssets: const DriveIntentImageAssets(driveLogo: _icon, closeIcon: _icon, searchIcon: _icon),
      );

  Future<void> send(String action) => sendRaw('{"type":"intent-$_intentId:$action"}');

  Future<void> sendRaw(
    String raw, {
    bool isMainFrame = true,
    String origin = _origin,
  }) async => controller.listener.onPostMessage!(
        WebMessage(data: raw),
        WebUri(origin),
        isMainFrame,
        _FakeReplyProxy(),
      );

  Future<NavigationActionPolicy?> navigate(Uri url, {bool isMainFrame = true}) =>
      params.shouldOverrideUrlLoading!(
        webViewController,
        NavigationAction(request: URLRequest(url: WebUri.uri(url)), isForMainFrame: isMainFrame),
      );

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

  @override
  PlatformWebMessageListener createPlatformWebMessageListener(
    PlatformWebMessageListenerCreationParams params,
  ) => _StubWebMessageListener(params);

  @override
  PlatformWebViewFeature createPlatformWebViewFeatureStatic() => _StubWebViewFeature();
}

class _StubWebViewFeature extends PlatformWebViewFeature {
  _StubWebViewFeature() : super.implementation(const PlatformWebViewFeatureCreationParams());

  @override
  Future<bool> isFeatureSupported(WebViewFeature feature) async => true;
}

class _StubWebMessageListener extends PlatformWebMessageListener {
  _StubWebMessageListener(super.params) : super.implementation();

  @override
  void dispose() {}
}

class _FakeReplyProxy extends Fake implements PlatformJavaScriptReplyProxy {}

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
  late PlatformWebMessageListener listener;
  bool failListener = false;
  Uri? loadedUrl;
  Uri? currentUrl;
  final scripts = <String>[];

  @override
  Future<WebUri?> getUrl() async {
    final url = currentUrl ?? loadedUrl;
    return url == null ? null : WebUri.uri(url);
  }

  @override
  Future<void> addWebMessageListener(PlatformWebMessageListener webMessageListener) async {
    if (failListener) throw StateError('no message listener');
    listener = webMessageListener;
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
