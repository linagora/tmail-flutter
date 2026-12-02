import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';
import 'package:workplace/presentation/router/drive_intent_route.dart';
import 'package:workplace/presentation/router/drive_intent_window_source.dart';

class _FakeWindowSource implements DriveIntentWindowSource {
  int starts = 0;
  int stops = 0;

  @override
  void start(DriveIntentRawHandler handler) => starts++;

  @override
  void stop() => stops++;
}

class _Delivered {
  final String raw;
  final String? origin;
  const _Delivered(this.raw, this.origin);
}

String _msg(String id, [String action = 'ready']) => '{"type":"intent-$id:$action"}';

void main() {
  late _FakeWindowSource source;
  late DriveIntentMessageRouter router;
  late List<_Delivered> delivered;

  DriveIntentRouteHandle register(String id, {bool Function(String?)? accepts}) =>
      router.register(DriveIntentRoute(
        intentId: id,
        acceptsOrigin: accepts ?? (_) => true,
        onMessage: (raw, origin) => delivered.add(_Delivered(raw, origin)),
      ));

  setUp(() {
    source = _FakeWindowSource();
    router = DriveIntentMessageRouter(windowSource: source);
    delivered = [];
  });

  group('DriveIntentMessageRouter::dispatch::', () {
    test('delivers a message to the route of its intent id', () {
      register('a');
      register('b');

      router.dispatch(_msg('b'), 'https://drive.example.com');

      expect(delivered.single.raw, _msg('b'));
      expect(delivered.single.origin, 'https://drive.example.com');
    });

    test('drops a message for an unknown intent id', () {
      register('a');

      router.dispatch(_msg('zzz'), 'https://drive.example.com');

      expect(delivered, isEmpty);
    });

    test('drops a message from an origin the route rejects', () {
      register('a', accepts: (origin) => origin == 'https://drive.example.com');

      router.dispatch(_msg('a'), 'https://evil.example.com');

      expect(delivered, isEmpty);
    });

    test('drops raw strings that are not intent messages', () {
      register('a');

      for (final raw in ['not json', '[]', '{"type":1}', '{"type":"other:ready"}', '{}']) {
        router.dispatch(raw, 'https://drive.example.com');
      }

      expect(delivered, isEmpty);
    });

    test('drops a late message after the route was cancelled', () {
      register('a').cancel();

      router.dispatch(_msg('a', 'done'), 'https://drive.example.com');

      expect(delivered, isEmpty);
    });
  });

  group('DriveIntentMessageRouter::register::', () {
    test('starts the window source on the first route and stops after the last', () {
      final first = register('a');
      final second = register('b');
      expect(source.starts, 1);

      first.cancel();
      expect(source.stops, 0);
      second.cancel();

      expect(source.stops, 1);
      expect(router.routeCount, 0);
    });

    test('throws on a duplicate intent id', () {
      register('a');

      expect(() => register('a'), throwsStateError);
    });

    test('cancel is idempotent and never removes a newer route of the same id', () {
      final first = register('a');
      first.cancel();
      register('a');
      first.cancel();

      expect(router.routeCount, 1);
      expect(source.stops, 1);
    });
  });
}
