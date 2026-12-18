import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';

class _Teardown implements SessionTeardownHandler {
  _Teardown(this.name, this.stage, this.events, {this.error, this.gate});

  @override
  final String name;
  @override
  final SessionTeardownStage stage;
  final List<String> events;
  final Object? error;
  final Future<void>? gate;

  @override
  Future<void> onTeardown() async {
    events.add('start $name');
    await gate;
    if (error != null) throw error!;
    events.add('end $name');
  }
}

class _Prepare implements SessionPrepareHandler {
  _Prepare(this.name, this.triggers, this.events, {this.error, this.gate});

  @override
  final String name;
  @override
  final Set<SessionEndTrigger> triggers;
  final List<String> events;
  final Object? error;
  final Future<void>? gate;

  @override
  Future<void> onPrepare(SessionEndContext context) async {
    events.add(name);
    await gate;
    if (error != null) throw error!;
  }
}

void main() {
  late SessionEndRegistry registry;
  late List<String> events;

  setUp(() {
    registry = SessionEndRegistry();
    events = [];
  });

  group('teardown', () {
    test('runs the stages in order whatever the registration order', () async {
      registry
        ..registerTeardown(_Teardown('close', SessionTeardownStage.close, events))
        ..registerTeardown(_Teardown('storage', SessionTeardownStage.storage, events))
        ..registerTeardown(_Teardown('session', SessionTeardownStage.session, events))
        ..registerTeardown(_Teardown('observability', SessionTeardownStage.observability, events));

      await registry.teardown();

      expect(
        events.where((event) => event.startsWith('end ')),
        ['end session', 'end observability', 'end storage', 'end close'],
      );
    });

    test('starts the handlers of one stage in registration order, a held one not holding back the next',
        () async {
      final gate = Completer<void>();
      registry
        ..registerTeardown(_Teardown('credentials', SessionTeardownStage.storage, events, gate: gate.future))
        ..registerTeardown(_Teardown('cache', SessionTeardownStage.storage, events));

      final teardown = registry.teardown();
      await pumpEventQueue();

      expect(events, ['start credentials', 'start cache', 'end cache']);
      gate.complete();
      await teardown;
    });

    test('runs the handlers of one stage together and waits for all before the next stage', () async {
      final gate = Completer<void>();
      registry
        ..registerTeardown(_Teardown('a', SessionTeardownStage.storage, events, gate: gate.future))
        ..registerTeardown(_Teardown('b', SessionTeardownStage.storage, events))
        ..registerTeardown(_Teardown('close', SessionTeardownStage.close, events));

      final teardown = registry.teardown();
      await pumpEventQueue();

      expect(events, ['start a', 'start b', 'end b']);

      gate.complete();
      await teardown;

      expect(events, ['start a', 'start b', 'end b', 'end a', 'start close', 'end close']);
    });

    test('a failing handler neither stops the others nor throws', () async {
      registry
        ..registerTeardown(_Teardown('broken', SessionTeardownStage.storage, events, error: StateError('x')))
        ..registerTeardown(_Teardown('sibling', SessionTeardownStage.storage, events))
        ..registerTeardown(_Teardown('close', SessionTeardownStage.close, events));

      await expectLater(registry.teardown(), completes);

      expect(events, containsAll(['end sibling', 'end close']));
    });
  });

  group('prepare', () {
    test('runs only the handlers of the trigger, in registration order', () async {
      registry
        ..registerPrepare(_Prepare('both', SessionEndTrigger.values.toSet(), events))
        ..registerPrepare(_Prepare('signOut', {SessionEndTrigger.userSignOut}, events))
        ..registerPrepare(_Prepare('switch', {SessionEndTrigger.accountSwitch}, events));

      await registry.prepare(const SessionEndContext(trigger: SessionEndTrigger.userSignOut));

      expect(events, ['both', 'signOut']);
    });

    test('starts a handler only after the one before it is done', () async {
      final gate = Completer<void>();
      registry
        ..registerPrepare(_Prepare('composers', {SessionEndTrigger.userSignOut}, events, gate: gate.future))
        ..registerPrepare(_Prepare('mailCache', {SessionEndTrigger.userSignOut}, events));

      final prepare = registry.prepare(const SessionEndContext(trigger: SessionEndTrigger.userSignOut));
      await pumpEventQueue();

      expect(events, ['composers']);
      gate.complete();
      await prepare;
      expect(events, ['composers', 'mailCache']);
    });

    test('a failing handler does not stop the next one', () async {
      registry
        ..registerPrepare(_Prepare('broken', {SessionEndTrigger.userSignOut}, events, error: StateError('x')))
        ..registerPrepare(_Prepare('next', {SessionEndTrigger.userSignOut}, events));

      await expectLater(
        registry.prepare(const SessionEndContext(trigger: SessionEndTrigger.userSignOut)),
        completes,
      );

      expect(events, ['broken', 'next']);
    });
  });
}
