import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/delegated_send_mode_tracker.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  final writer = EmailAddress('Alice', DelegationFixtures.aliceAddress);
  final bareUser = EmailAddress(null, DelegationFixtures.aliceAddress);

  late DelegatedSendModeTracker tracker;

  DelegatedSendMode modeOf(DelegateSendRight right, {bool isOnBehalfChosen = false}) =>
      DelegatedSendMode(right: right, isOnBehalfChosen: isOnBehalfChosen, writer: writer);

  setUp(() {
    final session = DelegationFixtures.withSendAs(DelegationFixtures.session());
    tracker = DelegatedSendModeTracker(ActiveAccount.delegated(session, DelegationFixtures.bobAccountId));
  });

  group('DelegatedSendModeTracker', () {
    test('SHOULD know no mode WHEN nothing was applied yet', () {
      expect(tracker.mode, isNull);
    });

    test('SHOULD keep the last mode applied', () {
      tracker.apply(modeOf(DelegateSendRight.choosable));
      tracker.apply(modeOf(DelegateSendRight.onBehalfOnly));

      expect(tracker.mode, modeOf(DelegateSendRight.onBehalfOnly));
    });

    test('SHOULD wait while the mode is pending and return once it is known', () async {
      tracker.apply(modeOf(DelegateSendRight.pending));
      var ready = false;
      unawaited(tracker.waitForRead().then((_) => ready = true));
      await pumpEventQueue();
      expect(ready, isFalse);

      tracker.apply(modeOf(DelegateSendRight.asOwner));
      await pumpEventQueue();

      expect(ready, isTrue);
      expect(tracker.mode, modeOf(DelegateSendRight.asOwner));
    });

    test('SHOULD return at once WHEN the mode is already known', () async {
      tracker.apply(modeOf(DelegateSendRight.choosable));
      var ready = false;

      unawaited(tracker.waitForRead().then((_) => ready = true));
      await pumpEventQueue();

      expect(ready, isTrue);
      expect(tracker.mode, modeOf(DelegateSendRight.choosable));
    });

    test('SHOULD NOT fail WHEN a known mode is applied again', () {
      tracker.apply(modeOf(DelegateSendRight.choosable));

      expect(() => tracker.apply(modeOf(DelegateSendRight.asOwner)), returnsNormally);
    });

    test('SHOULD send on behalf as the bare signed-in user WHEN no mode ever comes', () {
      fakeAsync((async) {
        var ready = false;
        unawaited(tracker.waitForRead().then((_) => ready = true));

        // One second short of the tracker's 10 s wait for the owner's rule, then the last second.
        async.elapse(const Duration(seconds: 9));
        expect(ready, isFalse);
        async.elapse(const Duration(seconds: 1));

        expect(ready, isTrue);
        expect(tracker.mode, DelegatedSendMode(
          right: DelegateSendRight.onBehalfOnly,
          isOnBehalfChosen: false,
          writer: bareUser,
        ));
      });
    });

    test('SHOULD keep my name and choice WHEN the mode stays pending', () {
      fakeAsync((async) {
        tracker.apply(modeOf(DelegateSendRight.pending, isOnBehalfChosen: true));
        unawaited(tracker.waitForRead());

        // The tracker's whole 10 s wait for the owner's rule.
        async.elapse(const Duration(seconds: 10));

        expect(tracker.mode, modeOf(DelegateSendRight.onBehalfOnly, isOnBehalfChosen: true));
      });
    });

    test('SHOULD wait for the new read WHEN a known rule goes pending again', () {
      fakeAsync((async) {
        tracker.apply(modeOf(DelegateSendRight.choosable));
        tracker.apply(modeOf(DelegateSendRight.pending));
        var ready = false;

        unawaited(tracker.waitForRead().then((_) => ready = true));
        async.flushMicrotasks();
        expect(ready, isFalse);

        tracker.apply(modeOf(DelegateSendRight.onBehalfOnly));
        async.flushMicrotasks();
        expect(ready, isTrue);
      });
    });

    test('SHOULD NOT wait again WHEN an earlier wait already gave up', () {
      fakeAsync((async) {
        unawaited(tracker.waitForRead());
        // The tracker's whole 10 s wait for the owner's rule.
        async.elapse(const Duration(seconds: 10));
        var ready = false;

        unawaited(tracker.waitForRead().then((_) => ready = true));
        async.flushMicrotasks();

        expect(ready, isTrue);
      });
    });
  });
}
