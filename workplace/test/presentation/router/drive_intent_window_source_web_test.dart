@TestOn('chrome')

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:universal_html/html.dart' as html;
import 'package:workplace/presentation/router/drive_intent_window_source.dart';

class _Received {
  final String data;
  final String? origin;
  final Object? source;
  const _Received(this.data, this.origin, this.source);
}

final _payload = jsonEncode({'type': 'intent-test:readyToUse'});

void _post(Object? data) => html.window.dispatchEvent(
      html.MessageEvent('message', data: data, origin: Uri.base.origin),
    );

void main() {
  late DriveIntentWindowSource source;
  late List<_Received> received;

  setUp(() {
    source = createDriveIntentWindowSource();
    received = [];
    source.start((data, origin, source) => received.add(_Received(data, origin, source)));
  });

  tearDown(() => source.stop());

  test('forwards browser MessageEvents with their origin', () {
    _post(_payload);

    expect(received.single.data, _payload);
    expect(received.single.origin, Uri.base.origin);
    expect(received.single.source, isA<html.MessageEvent>());
  });

  test('forwards object data as JSON', () {
    _post({'type': 'intent-test:readyToUse'});

    expect(received.single.data, _payload);
  });

  test('ignores data that is neither a string nor an object', () {
    _post(42);

    expect(received, isEmpty);
  });

  test('a second start does not duplicate deliveries', () {
    source.start((data, origin, source) => received.add(_Received(data, origin, source)));

    _post(_payload);

    expect(received, hasLength(1));
  });

  test('stops forwarding after stop', () {
    source.stop();

    _post(_payload);

    expect(received, isEmpty);
  });
}
