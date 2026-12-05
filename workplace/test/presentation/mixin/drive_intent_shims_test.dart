import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/mixin/drive_intent_shims.dart';

void main() {
  group('channelPostMessageShim', () {
    final shim = DriveIntentShims.channelPostMessageShim;

    test('posts through the JS channel, not a handler that takes targetOrigin', () {
      expect(shim, contains('${DriveIntentShims.channelName}.postMessage('));
      expect(shim, isNot(contains('callHandler')));
      expect(shim, isNot(contains('targetOrigin')));
    });

    test('sends strings as they are and everything else as JSON', () {
      expect(shim, contains("typeof data === 'string' ? data : JSON.stringify(data)"));
    });
  });

  group('noInputZoomShim', () {
    test('caps the viewport scale once, keeping the page content', () {
      const shim = DriveIntentShims.noInputZoomShim;
      expect(shim, contains('meta[name=viewport]'));
      expect(shim, contains("content + ', maximum-scale=1'"));
      expect(shim, contains('!/maximum-scale/.test(content)'));
    });
  });
}
