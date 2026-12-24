import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:fake_async/fake_async.dart';
import 'package:fcm/model/type_name.dart';
import 'package:flutter/widgets.dart' hide State;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:labels/utils/labels_constants.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/domain/state/get_all_label_state.dart';
import 'package:tmail_ui_user/features/labels/domain/usecases/get_all_label_interactor.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/action/push_notification_state_change_action.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/listener/label_change_listener.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _FakeGetAllLabelInteractor implements GetAllLabelInteractor {
  final Map<AccountId, Completer<Either<Failure, Success>>> answers = {};
  final List<AccountId> calls = [];
  final Set<AccountId> throwing = {};
  final Set<AccountId> failingOnce = {};

  @override
  Stream<Either<Failure, Success>> execute(AccountId accountId) async* {
    calls.add(accountId);
    if (throwing.contains(accountId)) throw Exception('Label/get');
    if (failingOnce.remove(accountId)) {
      yield Left(GetAllLabelFailure(Exception(), accountId));
      return;
    }
    yield await answers.putIfAbsent(accountId, Completer.new).future;
  }

  void answerLabels(AccountId accountId, List<Label> labels) => answers
      .putIfAbsent(accountId, Completer.new)
      .complete(Right(GetAllLabelSuccess(labels, null, accountId)));

  void answerFailure(AccountId accountId) => answers
      .putIfAbsent(accountId, Completer.new)
      .complete(Left(GetAllLabelFailure(Exception(), accountId)));
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final aliceAccountId = DelegationFixtures.aliceAccountId;
  final bobAccountId = DelegationFixtures.bobAccountId;
  final drLabel = Label(id: Id('dr'), keyword: KeyWordIdentifier('dr'));
  final workLabel = Label(id: Id('work'), keyword: KeyWordIdentifier('work'));
  Session sessionWithLabels({String state = 'state-1'}) {
    final session = DelegationFixtures.sessionWithBobCapabilities(
      {LabelsConstants.labelsCapability, CapabilityIdentifier.jmapMail},
      myExtraCapabilities: {LabelsConstants.labelsCapability},
    );
    return Session(
      session.capabilities,
      session.accounts,
      session.primaryAccounts,
      session.username,
      session.apiUrl,
      session.downloadUrl,
      session.uploadUrl,
      session.eventSourceUrl,
      State(state),
    );
  }
  final labelsSession = sessionWithLabels();

  late _FakeGetAllLabelInteractor interactor;
  late ProviderContainer container;

  RestrictedDistributionStatus status() => container.read(restrictedDistributionStatusProvider);

  Future<void> settle() => container.read(restrictedDistributionLoadProvider.future);

  setUp(() {
    interactor = _FakeGetAllLabelInteractor();
    container = ProviderContainer.test(overrides: [
      restrictedDistributionLabelInteractorProvider.overrideWithValue(interactor),
    ]);
    container.listen(restrictedDistributionStatusProvider, (_, _) {});
  });

  test('is unknown while no account is shown', () async {
    await settle();

    expect(status(), RestrictedDistributionStatus.unknown);
    expect(interactor.calls, isEmpty);
  });

  test('is off without asking the labels when the account has no labels capability', () async {
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    await settle();

    expect(status(), RestrictedDistributionStatus.off);
    expect(interactor.calls, isEmpty);
  });

  test('is unknown while the labels load, then on when they hold the dr label', () async {
    container.read(activeAccountProvider.notifier).applySession(labelsSession);

    expect(status(), RestrictedDistributionStatus.unknown);

    interactor.answerLabels(aliceAccountId, [workLabel, drLabel]);
    await settle();

    expect(status(), RestrictedDistributionStatus.on);
  });

  test('is off when the labels do not hold the dr label', () async {
    container.read(activeAccountProvider.notifier).applySession(labelsSession);
    interactor.answerLabels(aliceAccountId, [workLabel]);
    await settle();

    expect(status(), RestrictedDistributionStatus.off);
  });

  test('stays unknown when the labels fail to load', () async {
    container.read(activeAccountProvider.notifier).applySession(labelsSession);
    interactor.answerFailure(aliceAccountId);
    await pumpEventQueue();

    expect(status(), RestrictedDistributionStatus.unknown);
    expect(interactor.calls, [aliceAccountId]);
  });

  test('stops retrying after the last retry, then loads again when the app comes back to the screen', () {
    fakeAsync((async) {
      final container = ProviderContainer.test(overrides: [
        restrictedDistributionLabelInteractorProvider.overrideWithValue(interactor),
      ]);
      RestrictedDistributionStatus status() => container.read(restrictedDistributionStatusProvider);
      container.listen(restrictedDistributionStatusProvider, (_, _) {});
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      container.read(activeAccountProvider.notifier).applySession(labelsSession);
      interactor.throwing.add(aliceAccountId);
      async.elapse(const Duration(minutes: 2));
      expect(interactor.calls.length, maxRestrictedDistributionLoadRetries + 1);

      async.elapse(const Duration(minutes: 10));
      expect(interactor.calls.length, maxRestrictedDistributionLoadRetries + 1);
      expect(status(), RestrictedDistributionStatus.unknown);

      interactor.throwing.remove(aliceAccountId);
      interactor.answerLabels(aliceAccountId, [drLabel]);
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      async.elapse(Duration.zero);

      expect(interactor.calls.length, maxRestrictedDistributionLoadRetries + 2);
      expect(status(), RestrictedDistributionStatus.on);
      container.dispose();
    });
  });

  test('loads again when the server first refuses the labels', () {
    fakeAsync((async) {
      final container = ProviderContainer.test(overrides: [
        restrictedDistributionLabelInteractorProvider.overrideWithValue(interactor),
      ]);
      container.listen(restrictedDistributionStatusProvider, (_, _) {});
      interactor.failingOnce.add(aliceAccountId);
      interactor.answerLabels(aliceAccountId, [drLabel]);

      container.read(activeAccountProvider.notifier).applySession(labelsSession);
      async.elapse(const Duration(seconds: 1));

      expect(interactor.calls, [aliceAccountId, aliceAccountId]);
      expect(container.read(restrictedDistributionStatusProvider), RestrictedDistributionStatus.on);
      container.dispose();
    });
  });

  test('is unknown, not the previous off, once every reload of the labels failed', () {
    fakeAsync((async) {
      final container = ProviderContainer.test(overrides: [
        restrictedDistributionLabelInteractorProvider.overrideWithValue(interactor),
      ]);
      container.listen(restrictedDistributionStatusProvider, (_, _) {});
      interactor.answerLabels(aliceAccountId, [workLabel]);
      container.read(activeAccountProvider.notifier).applySession(labelsSession);
      async.elapse(Duration.zero);
      expect(container.read(restrictedDistributionStatusProvider), RestrictedDistributionStatus.off);

      interactor.throwing.add(aliceAccountId);
      LabelChangeListener.instance.dispatchActions([
        SynchronizeLabelOnForegroundAction(TypeName.labelType, State('state-2'), aliceAccountId),
      ]);
      async.elapse(const Duration(minutes: 2));

      expect(interactor.calls.length, maxRestrictedDistributionLoadRetries + 2);
      expect(container.read(restrictedDistributionStatusProvider), RestrictedDistributionStatus.unknown);
      container.dispose();
    });
  });

  test('does not carry on over to another account while its labels load', () async {
    container.read(activeAccountProvider.notifier).applySession(labelsSession);
    interactor.answerLabels(aliceAccountId, [drLabel]);
    await settle();
    expect(status(), RestrictedDistributionStatus.on);

    container.read(activeAccountProvider.notifier).select(bobAccountId);

    expect(status(), RestrictedDistributionStatus.unknown);
  });

  test('is off without asking the labels when the delegated account has no labels capability', () async {
    container.read(activeAccountProvider.notifier).applySession(
      DelegationFixtures.sessionWithBobCapabilities(
        {CapabilityIdentifier.jmapMail},
        myExtraCapabilities: {LabelsConstants.labelsCapability},
      ),
    );
    interactor.answerLabels(aliceAccountId, [drLabel]);
    await settle();
    expect(status(), RestrictedDistributionStatus.on);

    container.read(activeAccountProvider.notifier).select(bobAccountId);
    await settle();

    expect(status(), RestrictedDistributionStatus.off);
    expect(interactor.calls, [aliceAccountId]);
  });

  group('after a switch to another account', () {
    setUp(() async {
      container.read(activeAccountProvider.notifier).applySession(labelsSession);
      interactor.answerLabels(aliceAccountId, [workLabel]);
      await settle();
      expect(container.read(activeAccountProvider.notifier).select(bobAccountId), isTrue);
    });

    test('is unknown until the labels of the new account load, not the previous status', () async {
      expect(status(), RestrictedDistributionStatus.unknown);

      interactor.answerLabels(bobAccountId, [drLabel]);
      await settle();

      expect(status(), RestrictedDistributionStatus.on);
      expect(interactor.calls, [aliceAccountId, bobAccountId]);
    });
  });

  test('is unknown, not the previous status, when the labels of the new account throw', () async {
    container.read(activeAccountProvider.notifier).applySession(labelsSession);
    interactor.answerLabels(aliceAccountId, [workLabel]);
    await settle();
    interactor.throwing.add(bobAccountId);

    container.read(activeAccountProvider.notifier).select(bobAccountId);
    await pumpEventQueue();

    expect(status(), RestrictedDistributionStatus.unknown);
    expect(interactor.calls, [aliceAccountId, bobAccountId]);
  });

  test('does not load the labels again when the session of the same account is refreshed', () async {
    container.read(activeAccountProvider.notifier).applySession(labelsSession);
    interactor.answerLabels(aliceAccountId, [drLabel]);
    await settle();

    container.read(activeAccountProvider.notifier).applySession(sessionWithLabels(state: 'state-2'));
    await settle();

    expect(status(), RestrictedDistributionStatus.on);
    expect(interactor.calls, [aliceAccountId]);
  });

  group('once the status is known', () {
    setUp(() async {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      container.read(activeAccountProvider.notifier).applySession(labelsSession);
      interactor.answerLabels(aliceAccountId, [workLabel]);
      await settle();
      interactor.answers.remove(aliceAccountId);
    });

    void pushLabelChange(AccountId accountId) => LabelChangeListener.instance.dispatchActions([
          SynchronizeLabelOnForegroundAction(TypeName.labelType, State('state-2'), accountId),
        ]);

    test('loads the labels again on a pushed label change and is unknown, not off, while they load', () async {
      pushLabelChange(aliceAccountId);
      await pumpEventQueue();
      expect(status(), RestrictedDistributionStatus.unknown);

      interactor.answerLabels(aliceAccountId, [drLabel]);
      await settle();

      expect(status(), RestrictedDistributionStatus.on);
      expect(interactor.calls, [aliceAccountId, aliceAccountId]);
    });

    test('keeps on while the labels load again on a pushed label change', () async {
      pushLabelChange(aliceAccountId);
      interactor.answerLabels(aliceAccountId, [drLabel]);
      await settle();
      interactor.answers.remove(aliceAccountId);

      pushLabelChange(aliceAccountId);
      await pumpEventQueue();
      expect(status(), RestrictedDistributionStatus.on);

      interactor.answerLabels(aliceAccountId, [workLabel]);
      await settle();

      expect(status(), RestrictedDistributionStatus.off);
      expect(interactor.calls, [aliceAccountId, aliceAccountId, aliceAccountId]);
    });

    test('does not load the labels again on a label change pushed for another account', () async {
      pushLabelChange(bobAccountId);
      await pumpEventQueue();

      expect(status(), RestrictedDistributionStatus.off);
      expect(interactor.calls, [aliceAccountId]);
    });

    test('loads the labels again when the app comes back to the screen', () async {
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      interactor.answerLabels(aliceAccountId, [drLabel]);
      await settle();

      expect(status(), RestrictedDistributionStatus.on);
      expect(interactor.calls, [aliceAccountId, aliceAccountId]);
    });

    test('stops listening for label changes once disposed', () async {
      container.dispose();
      pushLabelChange(aliceAccountId);
      await pumpEventQueue();

      expect(interactor.calls, [aliceAccountId]);
    });
  });

  group('retryRestrictedDistributionLoad', () {
    test('retries with the default backoff, waiting at most the longest default delay', () {
      expect(retryRestrictedDistributionLoad(0, Exception()), const Duration(milliseconds: 200));
      expect(
        retryRestrictedDistributionLoad(maxRestrictedDistributionLoadRetries - 1, Exception()),
        const Duration(milliseconds: 6400),
      );
    });

    test('stops retrying once the last retry has failed', () {
      expect(retryRestrictedDistributionLoad(maxRestrictedDistributionLoadRetries, Exception()), isNull);
      expect(retryRestrictedDistributionLoad(1000, Exception()), isNull);
    });

    test('does not retry a programming error', () {
      expect(retryRestrictedDistributionLoad(0, StateError('bug')), isNull);
    });
  });
}
