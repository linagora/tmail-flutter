import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';

final mobileDrivePickerUrl = Uri.parse('https://drive.example.com/pick');

void installMobileDriveWebViewPlatform() {
  final previousPlatform = InAppWebViewPlatform.instance;
  InAppWebViewPlatform.instance = _StubWebViewPlatform();
  if (previousPlatform != null) {
    addTearDown(() => InAppWebViewPlatform.instance = previousPlatform);
  }
}

class MobileDriveWebView {
  final controller = StubDriveWebViewController();
  late final webViewController = InAppWebViewController.fromPlatform(platform: controller);
  late final PlatformInAppWebViewWidgetCreationParams params;

  void attach(WidgetTester tester) {
    final webView = find.byType(InAppWebView, skipOffstage: false);
    params = tester.widget<InAppWebView>(webView).platform.params;
    params.onWebViewCreated!(webViewController);
  }

  Future<NavigationActionPolicy?> navigate(Uri url, {bool isMainFrame = true}) =>
      params.shouldOverrideUrlLoading!(
        webViewController,
        NavigationAction(request: URLRequest(url: WebUri.uri(url)), isForMainFrame: isMainFrame),
      );

  void httpFailure({required bool isMainFrame}) => params.onReceivedHttpError!(
        webViewController,
        WebResourceRequest(url: WebUri.uri(mobileDrivePickerUrl), isForMainFrame: isMainFrame),
        WebResourceResponse(statusCode: 500),
      );
}

/// The creation params of the last stubbed web view, for asserting its scripts and settings.
PlatformInAppWebViewWidgetCreationParams? lastDriveWebViewParams;

class _StubWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    lastDriveWebViewParams = params;
    return _StubWebView(params);
  }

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

class _StubDriveReplyProxy extends Fake implements PlatformJavaScriptReplyProxy {}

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

class StubDriveWebViewController extends Fake implements PlatformInAppWebViewController {
  late JavaScriptHandlerCallback handler;
  late PlatformWebMessageListener _listener;

  Future<void> sendMainFrameMessage(String raw, String origin) async => _listener.onPostMessage!(
    WebMessage(data: raw), WebUri(origin), true, _StubDriveReplyProxy(),
  );

  @override
  Future<void> addWebMessageListener(PlatformWebMessageListener webMessageListener) async {
    _listener = webMessageListener;
  }

  @override
  Future<WebUri?> getUrl() async {
    final url = loadedUrl;
    return url == null ? null : WebUri.uri(url);
  }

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
