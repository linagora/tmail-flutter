import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';
import 'package:workplace/presentation/router/drive_intent_route.dart';
import 'package:workplace/presentation/router/drive_intent_window_source.dart';

class _FakeWindowSource implements DriveIntentWindowSource {
  int starts = 0;
  int stops = 0;

  @override
  void start(DriveIntentWindowHandler handler) => starts++;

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

  DriveIntentRouteHandle register(
    String id, {
    bool Function(String?)? accepts,
    bool Function(Object?)? acceptsSource,
    void Function(String, String?)? onMessage,
    void Function(Object)? onError,
  }) =>
      router.register(DriveIntentRoute(
        intentId: id,
        acceptsOrigin: accepts ?? (_) => true,
        acceptsSource: acceptsSource ?? (_) => true,
        onMessage: onMessage ?? (raw, origin) => delivered.add(_Delivered(raw, origin)),
        onError: onError,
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

      router.dispatch(_msg('b'), 'https://drive.example.com', null);

      expect(delivered.single.raw, _msg('b'));
      expect(delivered.single.origin, 'https://drive.example.com');
    });

    test('drops a message for an unknown intent id', () {
      register('a');

      router.dispatch(_msg('zzz'), 'https://drive.example.com', null);

      expect(delivered, isEmpty);
    });

    test('drops a message from an origin the route rejects', () {
      register('a', accepts: (origin) => origin == 'https://drive.example.com');

      router.dispatch(_msg('a'), 'https://evil.example.com', null);

      expect(delivered, isEmpty);
    });

    test('drops a message sent by another frame than the route\'s own', () {
      final own = Object();
      register('a', acceptsSource: (source) => identical(source, own));

      router.dispatch(_msg('a'), 'https://drive.example.com', Object());
      router.dispatch(_msg('a'), 'https://drive.example.com', null);
      expect(delivered, isEmpty);

      router.dispatch(_msg('a'), 'https://drive.example.com', own);
      expect(delivered, hasLength(1));
    });

    test('a throwing handler does not stop messages to other routes', () {
      register('a', onMessage: (_, __) => throw StateError('boom'));
      register('b');

      expect(
        () => router.dispatch(_msg('a'), 'https://drive.example.com', null),
        returnsNormally,
      );
      router.dispatch(_msg('b'), 'https://drive.example.com', null);

      expect(delivered.single.raw, _msg('b'));
    });

    test('fails the route of a malformed message for a known intent id', () {
      final errors = <Object>[];
      register('a', onMessage: (_, __) => throw const FormatException('bad data'), onError: errors.add);
      register('b');

      router.dispatch(_msg('a'), 'https://drive.example.com', null);
      router.dispatch(_msg('b'), 'https://drive.example.com', null);

      expect(errors.single, isA<FormatException>());
      expect(delivered.single.raw, _msg('b'));
    });

    test('a throwing failure handler is isolated too', () {
      register('a', onMessage: (_, __) => throw StateError('boom'), onError: (_) => throw StateError('again'));

      expect(
        () => router.dispatch(_msg('a'), 'https://drive.example.com', null),
        returnsNormally,
      );
    });

    test('drops raw strings that are not intent messages', () {
      register('a');

      for (final raw in ['not json', '[]', '{"type":1}', '{"type":"other:ready"}', '{}']) {
        router.dispatch(raw, 'https://drive.example.com', null);
      }

      expect(delivered, isEmpty);
    });

    test('drops a late message after the route was cancelled', () {
      register('a').cancel();

      router.dispatch(_msg('a', 'done'), 'https://drive.example.com', null);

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
