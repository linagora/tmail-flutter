import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/caching/session_end/cache_session_teardown.dart';

class _RecordingCachingManager extends Fake implements CachingManager {
  _RecordingCachingManager(this.events, {this.clearError, this.clearGate});

  final List<String> events;
  final Object? clearError;
  final Future<void>? clearGate;

  @override
  Future<void> clearAllOrThrow() async {
    events.add('clear started');
    await clearGate;
    if (clearError != null) {
      events.add('clear failed');
      throw clearError!;
    }
    events.add('clear done');
  }

  @override
  Future<void> clearAll() async => fail('the session end must not swallow cache errors');

  @override
  Future<void> closeHive({bool isolated = true}) async => events.add('hive closed');
}

void main() {
  late List<String> events;

  setUp(() => events = []);

  tearDown(Get.reset);

  SessionEndRegistry registryWith(_RecordingCachingManager cachingManager) {
    Get.put<CachingManager>(cachingManager);
    return SessionEndRegistry()
      ..registerTeardown(const HiveCloseSessionTeardown())
      ..registerTeardown(const CacheSessionTeardown());
  }

  test('the cache handler fails when a cache is left on disk', () async {
    final error = StateError('token box left on disk');
    Get.put<CachingManager>(_RecordingCachingManager(events, clearError: error));

    await expectLater(
      const CacheSessionTeardown().onTeardown(),
      throwsA(same(error)),
    );
  });

  test('closes Hive after the caches are cleared', () async {
    await registryWith(_RecordingCachingManager(events)).teardown();

    expect(events, ['clear started', 'clear done', 'hive closed']);
  });

  test('still closes Hive when a cache is left on disk, '
      'and the logout goes on', () async {
    final registry = registryWith(_RecordingCachingManager(
      events,
      clearError: StateError('token box left on disk'),
    ));

    await expectLater(registry.teardown(), completes);

    expect(events, ['clear started', 'clear failed', 'hive closed']);
  });

  test('does not close Hive while the caches are still being cleared', () async {
    final clearGate = Completer<void>();
    final teardown = registryWith(_RecordingCachingManager(
      events,
      clearGate: clearGate.future,
    )).teardown();
    await pumpEventQueue();

    expect(events, ['clear started']);

    clearGate.complete();
    await teardown;
    expect(events.last, 'hive closed');
  });
}
