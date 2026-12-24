@TestOn('vm')

import 'package:core/presentation/views/button/tmail_button_widget.dart';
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
import 'package:workplace/presentation/model/drive_intent_modal_dismiss.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';
import 'package:workplace/presentation/view/drive_intent_skeleton_loader.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal_shell.dart';

const _origin = 'https://drive.example.com';
const _intentId = 'pick-1';
final _url = Uri.parse('$_origin/pick');
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

void main() {
  group('closing', _closingTests);
  group('dismissal', _dismissalTests);
  group('handshake and pick', _handshakeTests);
  group('message filtering', _messageFilterTests);
  group('page loading', _pageLoadTests);
}

void _dismissalTests() {
  for (final dismiss in DriveIntentModalDismiss.values) {
    testWidgets('the picker barrier follows the ${dismiss.name} dismiss mode', (tester) async {
      final picker = await _openPicker(tester, dismiss: dismiss);
      picker.send('readyToUse');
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
      expect(picker.outcomes, [isA<DrivePickOutcomeCancelled>()]);
    });
  }
}

void _closingTests() {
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

  testWidgets('a route popped outside the picker returns nothing and ignores later messages', (tester) async {
    final picker = await _openPicker(tester);
    picker.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(picker.outcomes, [isNull]);

    picker.send('done');
    await tester.pump(const Duration(seconds: 21));
    expect(picker.outcomes, [isNull]);
    expect(picker.controller.scripts, isEmpty);
  });

  testWidgets('the close button on the skeleton cancels the picker', (tester) async {
    final picker = await _openPicker(tester);
    final closeButton = find.byWidgetPredicate(
      (widget) => widget is TMailButtonWidget && widget.onTapActionCallback != null,
    );
    expect(closeButton, findsOneWidget);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [isA<DrivePickOutcomeCancelled>()]);
  });

  testWidgets('a second picker ignores messages for the first intent', (tester) async {
    final first = await _openPicker(tester);
    first.send('cancel');
    await tester.pumpAndSettle();

    final second = await _openPicker(
      tester,
      intent: WorkplaceIntent(intentId: 'pick-2', intentUrl: _url, client: _origin),
    );
    second.send('done');
    await tester.pump();
    expect(second.outcomes, isEmpty);
    second.sendRaw('{"type":"intent-pick-2:cancel"}');
    await tester.pumpAndSettle();
    expect(second.outcomes, [isA<DrivePickOutcomeCancelled>()]);
  });
}

void _handshakeTests() {
  testWidgets('opens the mobile picker and completes the handshake', (tester) async {
    final picker = await _openPicker(tester);
    expect(picker.controller.loadedUrl, _url);
    expect(find.byType(DriveIntentSkeletonLoader), findsOneWidget);
    picker.send('ready');
    await tester.pump();
    expect(picker.controller.scripts, hasLength(1));
    picker.send('readyToUse');
    await tester.pump();
    expect(find.byType(DriveIntentSkeletonLoader), findsNothing);
    expect(picker.outcomes, isEmpty);
  });

  testWidgets('the ack hands the picker config to the page as the intent client', (tester) async {
    const client = 'https://client.example.com';
    final picker = await _openPicker(
      tester,
      intent: WorkplaceIntent(intentId: _intentId, intentUrl: _url, client: client),
    );
    picker.send('ready');
    await tester.pump();
    final ack = picker.controller.scripts.single;
    expect(ack, contains("new MessageEvent('message'"));
    expect(ack, contains('origin: "$client"'));
    expect(ack, contains('"sharingLink":{'));
    expect(ack, contains('"theme":{"type":"light"'));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ready without an intent client fails the picker', (tester) async {
    final picker = await _openPicker(
      tester,
      intent: WorkplaceIntent(intentId: _intentId, intentUrl: _url),
    );
    picker.send('ready');
    await tester.pumpAndSettle();
    expect(picker.controller.scripts, isEmpty);
    expect(picker.outcomes, [_failure(isA<WorkplaceNoIntentClientException>())]);
  });

  testWidgets('a data: intent loads the built-in fake page', (tester) async {
    final picker = await _openPicker(
      tester,
      intent: WorkplaceIntent(
        intentId: _intentId,
        intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
      ),
    );
    expect(picker.controller.loadedUrl, isNull);
    expect(picker.controller.loadedData, contains(_intentId));
    picker.sendRaw('{"type":"intent-$_intentId:cancel"}', origin: '*');
    await tester.pumpAndSettle();
    expect(picker.outcomes, [isA<DrivePickOutcomeCancelled>()]);
  });

  testWidgets('done returns every picked document in order', (tester) async {
    final picker = await _openPicker(tester);
    picker.sendRaw('{"type":"intent-$_intentId:done","document":['
        '{"id":"a","name":"a.pdf","size":1,"mimeType":"application/pdf"},'
        '{"id":"b","name":"b.png","size":2,"mimeType":"image/png"}]}');
    await tester.pumpAndSettle();
    final picked = picker.outcomes.single as DrivePickOutcomePicked;
    expect(picked.documents.map((d) => [d.id, d.name, d.size, d.mimeType]), [
      ['a', 'a.pdf', 1, 'application/pdf'],
      ['b', 'b.png', 2, 'image/png'],
    ]);
  });
}

void _messageFilterTests() {
  testWidgets('logs a malformed message and keeps the intent open', (tester) async {
    final logger = _CapturingLogger();
    AppLoggerRegistry.instance.registerHandler(logger);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
    final picker = await _openPicker(tester);
    picker.sendRaw('{not json');
    await tester.pump();

    expect(logger.records.single.rawMessage, startsWith('driveIntent: failed to parse message:'));
    expect(logger.records.single.level, Level.info);
    expect(picker.outcomes, isEmpty);
    picker.send('ready');
    await tester.pump();
    expect(picker.controller.scripts, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a done with a document that is not a list fails the picker', (tester) async {
    final picker = await _openPicker(tester);
    picker.sendRaw('{"type":"intent-$_intentId:done","document":1}');
    await tester.pumpAndSettle();

    expect(picker.outcomes, [_failure(isA<FormatException>())]);
    expect(find.byType(DriveIntentWebViewModal), findsNothing);
  });

  testWidgets('a Drive error is logged once with its message and status', (tester) async {
    final logger = _CapturingLogger();
    AppLoggerRegistry.instance.registerHandler(logger);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
    final picker = await _openPicker(tester);
    picker.sendRaw('{"type":"intent-$_intentId:error","error":{"message":"Picker unavailable","status":503}}');
    await tester.pumpAndSettle();

    final errors = logger.records.where((record) => record.level == Level.error);
    expect(errors.single.exception, isA<DriveIntentErrorException>()
        .having((error) => error.message, 'message', 'Picker unavailable')
        .having((error) => error.status, 'status', 503));
  });

  testWidgets('drops a message from another origin or without an origin', (tester) async {
    final picker = await _openPicker(tester);
    picker.sendRaw('{"type":"intent-$_intentId:done"}', origin: 'https://evil.example.com');
    picker.sendRaw('{"type":"intent-$_intentId:done"}', origin: null);
    await tester.pump();
    expect(picker.outcomes, isEmpty);
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('accepts a message from the intent client origin', (tester) async {
    const client = 'https://client.example.com';
    final picker = await _openPicker(
      tester,
      intent: WorkplaceIntent(intentId: _intentId, intentUrl: _url, client: client),
    );
    picker.sendRaw('{"type":"intent-$_intentId:cancel"}', origin: client);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [isA<DrivePickOutcomeCancelled>()]);
  });
}

void _pageLoadTests() {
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
    await tester.pump();
    expect(picker.outcomes, isEmpty);
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);
    picker.httpFailure(isMainFrame: true);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('main-frame load error closes the picker early, other frames do not', (tester) async {
    final picker = await _openPicker(tester);
    picker.loadError(isMainFrame: false);
    picker.loadError(isMainFrame: null);
    await tester.pump();
    expect(picker.outcomes, isEmpty);
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);

    picker.loadError(isMainFrame: true);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('a main-frame navigation off the Drive origin is cancelled and fails the picker', (tester) async {
    final picker = await _openPicker(tester);
    expect(picker.params.initialSettings!.useShouldOverrideUrlLoading, isTrue);
    expect(await picker.navigate('$_origin/next'), NavigationActionPolicy.ALLOW);
    expect(await picker.navigate('https://other.example.com/', isMainFrame: false), NavigationActionPolicy.ALLOW);
    expect(picker.outcomes, isEmpty);

    expect(await picker.navigate('https://other.example.com/'), NavigationActionPolicy.CANCEL);
    await tester.pumpAndSettle();
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('ready on a page that left the Drive origin fails the picker without the config', (tester) async {
    final picker = await _openPicker(tester);
    picker.controller.pageUrl = WebUri('https://other.example.com/');
    picker.send('ready');
    await tester.pumpAndSettle();
    expect(picker.controller.scripts, isEmpty);
    expect(picker.outcomes, [_failure(isA<DriveIntentPageLoadException>())]);
  });

  testWidgets('a load error after the picker is usable keeps it open', (tester) async {
    final picker = await _openPicker(tester);
    picker.send('readyToUse');
    await tester.pump();
    picker.loadError(isMainFrame: true);
    await tester.pump();
    expect(picker.outcomes, isEmpty);
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Matcher _failure(Matcher error) =>
    isA<DrivePickOutcomeFailed>().having((outcome) => outcome.error, 'error', error);

Future<_Picker> _openPicker(
  WidgetTester tester, {
  bool settle = true,
  WorkplaceIntent? intent,
  DriveIntentModalDismiss dismiss = DriveIntentModalDismiss.barrierOrBack,
}) async {
  final previousPlatform = InAppWebViewPlatform.instance;
  InAppWebViewPlatform.instance = _StubWebViewPlatform();
  if (previousPlatform != null) {
    addTearDown(() => InAppWebViewPlatform.instance = previousPlatform);
  }
  final picker = _Picker(intent: intent, dismiss: dismiss);
  final navigator = picker.navigator;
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
  _Picker({WorkplaceIntent? intent, this.dismiss = DriveIntentModalDismiss.barrierOrBack})
      : intent = intent ?? WorkplaceIntent(intentId: _intentId, intentUrl: _url, client: _origin);

  final WorkplaceIntent intent;
  final DriveIntentModalDismiss dismiss;
  final controller = _StubController();
  final outcomes = <DrivePickOutcome?>[];
  final navigator = GlobalKey<NavigatorState>();
  late final webViewController = InAppWebViewController.fromPlatform(platform: controller);
  late final PlatformInAppWebViewWidgetCreationParams params;
  Widget get modal => DriveIntentWebViewModal(
        dismiss: dismiss,
        intentLoader: () async => intent,
        filePickerConfig: const WorkplaceFilePickerConfigRequest(
          sharingLink: WorkplaceActionConfigRequest(),
          downloadLink: null,
          theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
        ),
        imageAssets: const DriveIntentImageAssets(driveLogo: _icon, closeIcon: _icon, searchIcon: _icon),
      );

  void send(String action) => sendRaw('{"type":"intent-$_intentId:$action"}');

  void sendRaw(String raw, {String? origin = _origin}) =>
      controller.handler(origin == null ? [raw] : [raw, origin]);

  Future<NavigationActionPolicy?> navigate(String url, {bool isMainFrame = true}) =>
      params.shouldOverrideUrlLoading!(
        webViewController,
        NavigationAction(request: URLRequest(url: WebUri(url)), isForMainFrame: isMainFrame),
      );

  void loadError({required bool? isMainFrame}) => params.onReceivedError!(
        webViewController,
        WebResourceRequest(url: WebUri.uri(_url), isForMainFrame: isMainFrame),
        WebResourceError(type: WebResourceErrorType.HOST_LOOKUP, description: 'offline'),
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
  String? loadedData;
  final scripts = <String>[];
  WebUri? pageUrl;

  // loadData pages report about:blank, like the plugin.
  @override
  Future<WebUri?> getUrl() async =>
      pageUrl ?? (loadedUrl == null ? WebUri('about:blank') : WebUri.uri(loadedUrl!));

  // loadData has too many parameters to override cleanly; only `data` matters.
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #loadData) {
      loadedData = invocation.namedArguments[#data] as String?;
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }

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
