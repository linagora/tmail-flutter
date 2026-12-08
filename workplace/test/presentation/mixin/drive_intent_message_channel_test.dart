import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/mixin/drive_intent_message_channel.dart';
import 'package:workplace/presentation/mixin/drive_intent_shims.dart';

bool _listenerSupported = true;

void main() {
  group('DriveIntentMessageChannel.originOf', () {
    test('strips the trailing slash', () {
      expect(DriveIntentMessageChannel.originOf('https://d.example/'), 'https://d.example');
    });

    test('keeps an origin without a trailing slash', () {
      expect(DriveIntentMessageChannel.originOf('https://d.example'), 'https://d.example');
    });

    test('keeps the opaque origin null', () {
      expect(DriveIntentMessageChannel.originOf('null'), 'null');
    });
  });

  group('DriveIntentMessageChannel.attach', () {
    late _FakeController controller;
    final delivered = <(String, String)>[];

    setUpAll(() => InAppWebViewPlatform.instance = _FakeWebViewPlatform());

    setUp(() {
      controller = _FakeController();
      delivered.clear();
      _listenerSupported = true;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    Future<void> attach() => DriveIntentMessageChannel.attach(
          InAppWebViewController.fromPlatform(platform: controller),
          (raw, origin) => delivered.add((raw, origin)),
        );

    void post(WebMessage message, {String? origin, bool isMainFrame = true}) {
      final listener = controller.listener!;
      listener.onPostMessage!(
        message,
        origin == null ? null : WebUri(origin),
        isMainFrame,
        _FakeReplyProxy(listener),
      );
    }

    test('Should register the listener under the channel name', () async {
      await attach();
      expect(controller.listener!.jsObjectName, DriveIntentShims.channelName);
    });

    test('Should deliver a main-frame string with the origin minus its trailing slash', () async {
      await attach();
      post(WebMessage(data: 'm'), origin: 'https://d.example/');
      expect(delivered, [('m', 'https://d.example')]);
    });

    test('Should deliver the opaque origin as null', () async {
      await attach();
      post(WebMessage(data: 'm'));
      expect(delivered, [('m', 'null')]);
    });

    test('Should drop a subframe message', () async {
      await attach();
      post(WebMessage(data: 'm'), origin: 'https://d.example', isMainFrame: false);
      expect(delivered, isEmpty);
    });

    test('Should drop a message that is not a string', () async {
      await attach();
      post(WebMessage(data: Uint8List(1), type: WebMessageType.ARRAY_BUFFER), origin: 'https://d.example');
      expect(delivered, isEmpty);
    });

    test('Should fail on Android without the message listener feature', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      _listenerSupported = false;
      await expectLater(attach(), throwsA(isA<DriveIntentPageLoadException>()));
      expect(controller.listener, isNull);
    });
  });
}

class _FakeWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformWebMessageListener createPlatformWebMessageListener(PlatformWebMessageListenerCreationParams params) =>
      _FakeListener(params);

  @override
  PlatformWebViewFeature createPlatformWebViewFeatureStatic() => _FakeWebViewFeature();
}

class _FakeListener extends PlatformWebMessageListener {
  _FakeListener(PlatformWebMessageListenerCreationParams params) : super.implementation(params);
}

class _FakeReplyProxy extends PlatformJavaScriptReplyProxy {
  _FakeReplyProxy(PlatformWebMessageListener listener)
      : super.implementation(PlatformJavaScriptReplyProxyCreationParams(webMessageListener: listener));
}

class _FakeWebViewFeature extends PlatformWebViewFeature {
  _FakeWebViewFeature() : super.implementation(const PlatformWebViewFeatureCreationParams());

  @override
  Future<bool> isFeatureSupported(WebViewFeature feature) async => _listenerSupported;
}

class _FakeController extends Fake implements PlatformInAppWebViewController {
  PlatformWebMessageListener? listener;

  @override
  Future<void> addWebMessageListener(PlatformWebMessageListener webMessageListener) async {
    listener = webMessageListener;
  }
}
