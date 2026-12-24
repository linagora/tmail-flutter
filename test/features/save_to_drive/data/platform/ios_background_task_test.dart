import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/platform/ios_background_task.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('twake.mail/background_task');
  const task = IosBackgroundTask();
  const taskId = 42;

  late List<String> events;
  Object? endArguments;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    events = [];
    endArguments = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      events.add(call.method);
      switch (call.method) {
        case 'begin':
          expect(call.arguments, containsPair('name', 'Drive upload'));
          return taskId;
        case 'end':
          endArguments = call.arguments;
          return null;
        default:
          fail('Unexpected channel method ${call.method}');
      }
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('runs the body without channel calls outside iOS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    final value = await task.run(() async => 'saved', onExpire: () {
      fail('A passthrough task cannot expire');
    });

    expect(value, 'saved');
    expect(events, isEmpty);
  });

  test('begins and ends the native task around the body', () async {
    final value = await task.run(() async {
      events.add('body');
      return 'saved';
    }, onExpire: () {});

    expect(value, 'saved');
    expect(events, ['begin', 'body', 'end']);
    expect(endArguments, {'id': taskId});
  });

  test('ends the native task when the body throws', () async {
    final error = StateError('upload failed');
    await expectLater(task.run<void>(() async => throw error, onExpire: () {}),
      throwsA(same(error)));

    expect(events, ['begin', 'end']);
  });

  test('delivers expiry for the matching id only once', () async {
    final enteredBody = Completer<void>();
    final finishBody = Completer<void>();
    var expirationCount = 0;

    final result = task.run(() {
      enteredBody.complete();
      return finishBody.future;
    }, onExpire: () => expirationCount++);

    Future<void> sendExpiry(int id) async {
      final message = channel.codec.encodeMethodCall(MethodCall('expired', id));
      await messenger.handlePlatformMessage(
        channel.name, message, (_) {},
      );
    }

    await enteredBody.future;
    try {
      await sendExpiry(taskId + 1);
      expect(expirationCount, 0);
      await sendExpiry(taskId);
      await sendExpiry(taskId);
      expect(expirationCount, 1);
    } finally {
      finishBody.complete();
      await result;
    }
    expect(events, ['begin', 'end']);
  });

  test('runs the body when begin fails', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      events.add(call.method);
      throw PlatformException(code: 'unavailable');
    });

    final value = await task.run(() async => 'saved', onExpire: () {});

    expect(value, 'saved');
    expect(events, ['begin']);
  });

  test('runs the body without ending a task when iOS grants none', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      events.add(call.method);
      return null;
    });

    final value = await task.run(() async => 'saved', onExpire: () {
      fail('No task was granted, so nothing can expire');
    });

    expect(value, 'saved');
    expect(events, ['begin']);
  });

  test('returns the body value when end fails and ignores a late expiry', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      events.add(call.method);
      if (call.method == 'end') throw PlatformException(code: 'gone');
      return taskId;
    });
    var expirations = 0;

    final value = await task.run(() async => 'saved', onExpire: () => expirations++);
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('expired', taskId)),
      (_) {},
    );

    expect(value, 'saved');
    expect(events, ['begin', 'end']);
    expect(expirations, 0);
  });
}
