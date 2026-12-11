import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/headless_drive_intent_host.dart';
import 'package:workplace/presentation/intent_client/live_drive_web_views.dart';

Object? _loadError;
final _created = <_FakeHeadless>[];
final _href = Uri.parse('https://drive.example/intent');

void main() {
  late HeadlessDriveIntentHost host;
  final messages = <(String, String)>[];
  final failures = <Object>[];
  var rendererGone = 0;

  setUpAll(() => InAppWebViewPlatform.instance = _FakeWebViewPlatform());

  setUp(() {
    _loadError = null;
    _created.clear();
    messages.clear();
    failures.clear();
    rendererGone = 0;
    host = HeadlessDriveIntentHost();
    // iOS skips the Android-only message listener feature check.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await LiveDriveWebViews.closeAll();
  });

  Future<void> open([Uri? href]) async {
    await host.open(
      href ?? _href,
      onMessage: (raw, origin) => messages.add((raw, origin)),
      onPageLoadFailed: failures.add,
      onRendererGone: () => rendererGone++,
    );
    await pumpEventQueue();
  }

  InAppWebViewController controllerOf(_FakeHeadless webView) =>
      InAppWebViewController.fromPlatform(platform: webView.controller);

  Future<NavigationActionPolicy?> navigate(String url, {bool isForMainFrame = true}) {
    final webView = _created.last;
    return webView.params.shouldOverrideUrlLoading!(
      controllerOf(webView),
      NavigationAction(request: URLRequest(url: WebUri(url)), isForMainFrame: isForMainFrame),
    );
  }

  void postMessage(String origin) {
    final listener = _created.last.controller.listener!;
    listener.onPostMessage!(WebMessage(data: 'm'), WebUri(origin), true, _FakeReplyProxy(listener));
  }

  test('Should report a main-frame load error and dispose the WebView on close', () async {
    await open();
    final webView = _created.single;

    webView.params.onReceivedError!(
      controllerOf(webView),
      WebResourceRequest(url: WebUri('https://drive.example/'), isForMainFrame: false),
      WebResourceError(type: WebResourceErrorType.HOST_LOOKUP, description: ''),
    );
    expect(failures, isEmpty);

    webView.params.onReceivedError!(
      controllerOf(webView),
      WebResourceRequest(url: WebUri('https://drive.example/'), isForMainFrame: true),
      WebResourceError(type: WebResourceErrorType.HOST_LOOKUP, description: ''),
    );
    expect(failures.single, isA<DriveIntentPageLoadException>());

    await host.close();
    expect(webView.disposed, isTrue);

    await open();
    expect(_created, hasLength(2));
    expect(_created.last.disposed, isFalse);
  });

  test('Should report renderer loss and start a new WebView on the next open', () async {
    await open();
    final first = _created.single;

    first.params.onRenderProcessGone!(controllerOf(first), RenderProcessGoneDetail(didCrash: true));
    expect(rendererGone, 1);

    await host.close();
    await open();

    expect(_created, hasLength(2));
    expect(first.disposed, isTrue);
    expect(_created.last.disposed, isFalse);
  });

  test('Should keep a closing WebView registered until it is disposed', () async {
    await open();
    final webView = _created.single;
    final gate = Completer<void>();
    webView.disposeGate = gate.future;

    final closing = host.close();
    var closedAll = false;
    final closeAll = LiveDriveWebViews.closeAll().then((_) => closedAll = true);
    await pumpEventQueue();
    expect(closedAll, isFalse);

    gate.complete();
    await closing;
    await closeAll;
    expect(webView.disposed, isTrue);
    expect(closedAll, isTrue);
  });

  test('Should report iOS renderer termination as renderer gone', () async {
    await open();
    final webView = _created.single;

    webView.params.onWebContentProcessDidTerminate!(controllerOf(webView));
    expect(rendererGone, 1);

    await host.close();
  });

  test('Should report a main-frame HTTP error as a page load failure', () async {
    await open();
    final webView = _created.single;

    webView.params.onReceivedHttpError!(
      controllerOf(webView),
      WebResourceRequest(url: WebUri('https://drive.example/'), isForMainFrame: false),
      WebResourceResponse(statusCode: 500),
    );
    expect(failures, isEmpty);

    webView.params.onReceivedHttpError!(
      controllerOf(webView),
      WebResourceRequest(url: WebUri('https://drive.example/'), isForMainFrame: true),
      WebResourceResponse(statusCode: 500),
    );
    expect(failures.single, isA<DriveIntentPageLoadException>());

    await host.close();
  });

  test('Should dispatch the intent data to the page on the intent origin', () async {
    await open();
    final controller = _created.single.controller;

    await host.postData({'type': 'ready'}, href: _href, client: 'drive');

    expect(controller.evaluatedSources, hasLength(1));
    expect(controller.evaluatedSources.single, contains("window.dispatchEvent(new MessageEvent('message'"));
    expect(controller.evaluatedSources.single, contains('"type":"ready"'));
    expect(controller.evaluatedSources.single, contains('"drive"'));
  });

  test('Should refuse to post data for an invalid client, an off-origin page or no WebView', () async {
    await open();

    await expectLater(
      host.postData({'type': 'ready'}, href: _href, client: '*'),
      throwsA(isA<WorkplaceNoIntentClientException>()),
    );

    _created.single.controller.currentUrl = WebUri('https://evil.example/');
    await expectLater(
      host.postData({'type': 'ready'}, href: _href, client: 'drive'),
      throwsA(isA<DriveIntentPageLoadException>()),
    );

    await host.close();
    await expectLater(
      host.postData({'type': 'ready'}, href: _href, client: 'drive'),
      throwsA(isA<DriveIntentPageLoadException>()),
    );
  });

  test('Should put the data in the event data and the client in its origin, JSON-escaped', () async {
    await open();

    await host.postData({'name': '</script>"x'}, href: _href, client: 'https://mail.example');

    final source = _created.single.controller.evaluatedSources.single;
    expect(source, contains(r'data: {"name":"</script>\"x"}'));
    expect(source, contains('origin: "https://mail.example"'));
  });

  test('Should run no script in the page when a post is refused', () async {
    await open();
    final controller = _created.single.controller;

    await expectLater(
      host.postData({'type': 'ready'}, href: _href, client: '*'),
      throwsA(isA<WorkplaceNoIntentClientException>()),
    );
    controller.currentUrl = WebUri('https://evil.example/');
    await expectLater(
      host.postData({'type': 'ready'}, href: _href, client: 'drive'),
      throwsA(isA<DriveIntentPageLoadException>()),
    );

    expect(controller.evaluatedSources, isEmpty);
  });

  test('Should report a page load failure without the raw plugin message', () async {
    _loadError = StateError('raw plugin message');
    await open();

    expect(failures.single, isA<DriveIntentPageLoadException>());
    expect((failures.single as DriveIntentPageLoadException).reason, 'StateError');
  });

  test('Should cancel a main-frame navigation off the intent origin', () async {
    await open();

    expect(await navigate('https://evil.example/'), NavigationActionPolicy.CANCEL);
    expect(failures.single, isA<DriveIntentPageLoadException>());

    expect(await navigate('https://drive.example/next'), NavigationActionPolicy.ALLOW);
    expect(await navigate('https://evil.example/', isForMainFrame: false), NavigationActionPolicy.ALLOW);
    expect(failures, hasLength(1));
  });

  test('Should drop a message while the page is off the intent origin', () async {
    await open();

    postMessage('https://drive.example');
    await pumpEventQueue();
    expect(messages, [('m', 'https://drive.example')]);

    _created.last.controller.currentUrl = WebUri('https://evil.example/');
    postMessage('https://evil.example');
    await pumpEventQueue();
    expect(messages, hasLength(1));
  });

  test('Should load the intent href and be closed by LiveDriveWebViews.closeAll', () async {
    await open();
    final webView = _created.single;
    expect(webView.controller.loadedUrl, WebUri.uri(_href));

    await LiveDriveWebViews.closeAll();
    expect(webView.disposed, isTrue);
  });

  test('Should reject an intent href that is not allowed', () async {
    await expectLater(open(Uri.parse('ftp://drive.example/')), throwsA(isA<DriveIntentPageLoadException>()));
    expect(_created, isEmpty);
  });
}

class _FakeWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformHeadlessInAppWebView createPlatformHeadlessInAppWebView(
    PlatformHeadlessInAppWebViewCreationParams params,
  ) {
    final webView = _FakeHeadless(params);
    _created.add(webView);
    return webView;
  }

  @override
  PlatformWebMessageListener createPlatformWebMessageListener(PlatformWebMessageListenerCreationParams params) =>
      _FakeListener(params);
}

class _FakeHeadless extends PlatformHeadlessInAppWebView {
  _FakeHeadless(PlatformHeadlessInAppWebViewCreationParams params) : super.implementation(params);

  final controller = _FakeController();
  bool disposed = false;
  Future<void>? disposeGate;

  @override
  PlatformInAppWebViewController? get webViewController => controller;

  @override
  Future<void> run() async => params.onWebViewCreated?.call(controllerOf());

  @override
  Future<void> dispose() async {
    await disposeGate;
    disposed = true;
  }

  InAppWebViewController controllerOf() => InAppWebViewController.fromPlatform(platform: controller);
}

class _FakeController extends Fake implements PlatformInAppWebViewController {
  PlatformWebMessageListener? listener;
  WebUri? currentUrl = WebUri.uri(_href);
  WebUri? loadedUrl;
  final evaluatedSources = <String>[];

  @override
  Future<dynamic> evaluateJavascript({required String source, ContentWorld? contentWorld}) async {
    evaluatedSources.add(source);
    return null;
  }

  @override
  Future<void> addWebMessageListener(PlatformWebMessageListener webMessageListener) async {
    listener = webMessageListener;
  }

  @override
  Future<void> loadUrl({required URLRequest urlRequest, @Deprecated('Use allowingReadAccessTo instead') Uri? iosAllowingReadAccessTo, WebUri? allowingReadAccessTo}) async {
    final error = _loadError;
    if (error != null) throw error;
    loadedUrl = urlRequest.url;
  }

  @override
  Future<WebUri?> getUrl() async => currentUrl;
}

class _FakeListener extends PlatformWebMessageListener {
  _FakeListener(PlatformWebMessageListenerCreationParams params) : super.implementation(params);
}

class _FakeReplyProxy extends PlatformJavaScriptReplyProxy {
  _FakeReplyProxy(PlatformWebMessageListener listener)
      : super.implementation(PlatformJavaScriptReplyProxyCreationParams(webMessageListener: listener));
}
