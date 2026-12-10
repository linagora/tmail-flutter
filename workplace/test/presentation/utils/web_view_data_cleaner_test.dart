import 'package:core/utils/platform_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/live_drive_web_views.dart';
import 'package:workplace/presentation/utils/web_view_data_cleaner.dart';

final _calls = <String>[];
bool _cookieWipeFails = false;

void main() {
  // CookieManager/WebStorageManager cache their instance, so the fake platform is set once.
  setUpAll(() => InAppWebViewPlatform.instance = _FakeWebViewPlatform());

  setUp(() {
    _calls.clear();
    _cookieWipeFails = false;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    PlatformInfo.isTestingForWeb = false;
  });

  test('Should delete cookies and all web storage on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await clearAllWebViewData();
    expect(_calls, ['cookies', 'android storage']);
  });

  test('Should close live Drive WebViews before wiping cookies', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    LiveDriveWebViews.add(() async => _calls.add('webview closed'));
    await clearAllWebViewData();
    expect(_calls, ['webview closed', 'cookies', 'android storage']);
  });

  test('Should delete cookies and all website data since epoch on iOS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await clearAllWebViewData();
    expect(_calls, ['cookies', 'ios storage since 0']);
  });

  test('Should still wipe storage when the cookie wipe fails', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    _cookieWipeFails = true;
    await clearAllWebViewData();
    expect(_calls, ['cookies', 'android storage']);
  });

  test('Should do nothing on web', () async {
    PlatformInfo.isTestingForWeb = true;
    await clearAllWebViewData();
    expect(_calls, isEmpty);
  });
}

class _FakeWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformCookieManager createPlatformCookieManager(PlatformCookieManagerCreationParams params) =>
      _FakeCookieManager(params);

  @override
  PlatformWebStorageManager createPlatformWebStorageManager(PlatformWebStorageManagerCreationParams params) =>
      _FakeWebStorageManager(params);
}

class _FakeCookieManager extends PlatformCookieManager {
  _FakeCookieManager(PlatformCookieManagerCreationParams params) : super.implementation(params);

  @override
  Future<bool> deleteAllCookies() async {
    _calls.add('cookies');
    if (_cookieWipeFails) throw Exception('cookie store locked');
    return true;
  }
}

class _FakeWebStorageManager extends PlatformWebStorageManager {
  _FakeWebStorageManager(PlatformWebStorageManagerCreationParams params) : super.implementation(params);

  @override
  Future<void> deleteAllData() async => _calls.add('android storage');

  @override
  Future<void> removeDataModifiedSince({required Set<WebsiteDataType> dataTypes, required DateTime date}) async =>
      _calls.add('ios storage since ${date.millisecondsSinceEpoch}');
}
