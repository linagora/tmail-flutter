import 'dart:async';

import 'package:delegation/model/delegate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/delegate_send_as_changes_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/my_delegates_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';

import '../../../../fixtures/delegate_fakes.dart';
import '../../../../fixtures/delegated_to_me_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';

typedef FinishRead = void Function(Completer<List<Delegate>> read);
typedef FinishChange = void Function(Completer<List<Delegate>?> change);

void main() {
  final bob = Delegate(id: Id('bob-delegate'), username: DelegationFixtures.bobAddress);
  final carol = Delegate(id: Id('carol-delegate'), username: DelegationFixtures.carolAddress);

  late ProviderContainer container;
  late FakeDelegateRepository repository;
  late Session session;

  MyDelegatesNotifier notifier() => container.read(myDelegatesProvider.notifier);
  AsyncValue<List<Delegate>> stateOf() => container.read(myDelegatesProvider);

  setUp(() {
    repository = FakeDelegateRepository();
    session = DelegationFixtures.withSendAs(DelegationFixtures.session());
    container = ProviderContainer(overrides: [
      delegateRepositoryProvider.overrideWithValue(repository),
    ]);
    container.listen(myDelegatesProvider, (_, __) {});
  });

  tearDown(() => container.dispose());

  group('load', () {
    test('should be loading before the first read', () {
      expect(stateOf(), isA<AsyncLoading<List<Delegate>>>());
    });

    test('should read the delegates of the signed-in account', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();

      expect(repository.getCalls, [DelegationFixtures.aliceAccountId]);
      repository.pendingGets.single.complete([bob, carol]);
      await load;

      expect(stateOf().value, [bob, carol]);
    });

    test('should give an empty list when no one has access', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.complete([]);
      await load;

      expect(stateOf(), isA<AsyncData<List<Delegate>>>());
      expect(stateOf().value, isEmpty);
    });

    test('should show an error when the read fails', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.completeError(Exception('boom'));
      await load;

      expect(stateOf(), isA<AsyncError<List<Delegate>>>());
    });

    test('should go back to loading and then list on retry after a failure', () async {
      final failed = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.completeError(Exception('boom'));
      await failed;

      final retry = notifier().load(session);
      expect(stateOf(), isA<AsyncLoading<List<Delegate>>>());
      await untilRepositoryCalled();
      repository.pendingGets.last.complete([bob]);
      await retry;

      expect(stateOf().value, [bob]);
    });

    for (final (outcome, finishFirstRead) in <(String, FinishRead)>[
      ('list', (read) => read.complete([bob])),
      ('failure', (read) => read.completeError(Exception('boom'))),
    ]) {
      test('should not let a slow earlier $outcome overwrite a newer list', () async {
        final first = notifier().load(session);
        await untilRepositoryCalled();
        final second = notifier().load(session);
        await untilRepositoryCalled();

        repository.pendingGets.last.complete([carol]);
        await second;
        finishFirstRead(repository.pendingGets.first);
        await first;

        expect(stateOf().value, [carol]);
      });
    }

    test('should keep the current list while reading it again', () async {
      final first = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.complete([bob]);
      await first;

      final reload = notifier().load(session);
      await untilRepositoryCalled();
      expect(stateOf(), isA<AsyncData<List<Delegate>>>());
      expect(stateOf().value, [bob]);

      repository.pendingGets.last.complete([bob, carol]);
      await reload;
      expect(stateOf().value, [bob, carol]);
    });

    test('should drop a read that finishes after dispose', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();
      container.dispose();

      repository.pendingGets.single.complete([bob]);
      await expectLater(load, completes);
    });

    test('should drop a read that finishes after the By me tab stops listening', () async {
      final tabContainer = ProviderContainer(overrides: [
        delegateRepositoryProvider.overrideWithValue(repository),
      ]);
      addTearDown(tabContainer.dispose);
      final tab = tabContainer.listen(myDelegatesProvider, (_, __) {});
      final load = tabContainer.read(myDelegatesProvider.notifier).load(session);
      await untilRepositoryCalled();

      tab.close();
      await tabContainer.pump();
      expect(tabContainer.exists(myDelegatesProvider), isFalse);

      repository.pendingGets.single.complete([bob]);
      await expectLater(load, completes);
    });
  });

  group('show', () {
    test('should list the given delegates without reading', () {
      notifier().show([bob]);

      expect(stateOf().value, [bob]);
      expect(repository.getCalls, isEmpty);
    });

    test('should drop a read in flight so it cannot overwrite the shown list', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();

      notifier().show([bob]);
      repository.pendingGets.single.complete([carol]);
      await load;

      expect(stateOf().value, [bob]);
    });

    test('should let a read started after it replace the shown list', () async {
      notifier().show([bob]);
      final load = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.complete([carol]);
      await load;

      expect(stateOf().value, [carol]);
    });
  });

  group('showReread', () {
    test('should show the re-read list without reading WHEN nothing was shown since the dialog opened', () {
      notifier().show([bob]);
      final listVersion = notifier().listVersion;

      notifier().showReread(session, [carol], listVersion: listVersion);

      expect(stateOf().value, [carol]);
      expect(repository.getCalls, isEmpty);
    });

    test('should read the list again instead of the re-read one WHEN a newer list was shown since the dialog opened', () async {
      notifier().show([bob]);
      final listVersion = notifier().listVersion;
      notifier().show([bob, carol]);

      notifier().showReread(session, [bob], listVersion: listVersion);
      await untilRepositoryCalled();

      expect(stateOf().value, [bob, carol]);
      expect(repository.getCalls, hasLength(1));
    });

    test('should read the list again WHEN the request could not re-read it', () async {
      notifier().show([bob]);

      notifier().showReread(session, null, listVersion: notifier().listVersion);
      await untilRepositoryCalled();

      expect(repository.getCalls, hasLength(1));
    });
  });

  group('lastUsernames', () {
    test('should be empty before any list is shown', () {
      expect(notifier().lastUsernames, isEmpty);
    });

    test('should give the usernames of a list read', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.complete([bob, carol]);
      await load;

      expect(notifier().lastUsernames, {DelegationFixtures.bobAddress, DelegationFixtures.carolAddress});
    });

    test('should give the usernames of a list shown', () {
      notifier().show([bob]);

      expect(notifier().lastUsernames, {DelegationFixtures.bobAddress});
    });

    test('should keep the last usernames while a reload runs and after it fails', () async {
      notifier().show([bob]);
      final reload = notifier().load(session);
      await untilRepositoryCalled();

      expect(stateOf(), isA<AsyncData<List<Delegate>>>());
      expect(notifier().lastUsernames, {DelegationFixtures.bobAddress});

      repository.pendingGets.single.completeError(Exception('boom'));
      await reload;

      expect(notifier().lastUsernames, {DelegationFixtures.bobAddress});
    });

    test('should show the error with Retry WHEN a reload of a shown list fails, since the list may no longer be right', () async {
      notifier().show([bob]);
      final reload = notifier().load(session);
      await untilRepositoryCalled();

      repository.pendingGets.single.completeError(Exception('boom'));
      await reload;

      expect(stateOf(), isA<AsyncError<List<Delegate>>>());
    });

    test('should keep the shown list WHEN a reload asked to keep it fails', () async {
      notifier().show([bob]);
      final reload = notifier().load(session, keepListOnFailure: true);
      await untilRepositoryCalled();

      repository.pendingGets.single.completeError(Exception('boom'));
      await reload;

      expect(stateOf(), isA<AsyncData<List<Delegate>>>());
      expect(stateOf().value, [bob]);
    });

    test('should keep the read list WHEN a reload asked to keep it fails after that read', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();
      repository.pendingGets.single.complete([bob]);
      await load;

      final reload = notifier().load(session, keepListOnFailure: true);
      await untilRepositoryCalled();
      repository.pendingGets.last.completeError(Exception('boom'));
      await reload;

      expect(stateOf().value, [bob]);
    });

    test('should show the error WHEN a reload asked to keep the list fails while an earlier reload that must report it is unresolved', () async {
      notifier().show([bob]);
      unawaited(notifier().load(session));
      final keptReload = notifier().load(session, keepListOnFailure: true);
      await untilRepositoryCalled();

      repository.pendingGets.last.completeError(Exception('boom'));
      await keptReload;

      expect(stateOf(), isA<AsyncError<List<Delegate>>>());
    });

    test('should show the error WHEN a first read asked to keep the list fails, since there is no list', () async {
      final load = notifier().load(session, keepListOnFailure: true);
      await untilRepositoryCalled();

      repository.pendingGets.single.completeError(Exception('boom'));
      await load;

      expect(stateOf(), isA<AsyncError<List<Delegate>>>());
    });

    test('should not take the list of a stale read', () async {
      final load = notifier().load(session);
      await untilRepositoryCalled();
      notifier().show([bob]);
      repository.pendingGets.single.complete([carol]);
      await load;

      expect(notifier().lastUsernames, {DelegationFixtures.bobAddress});
    });
  });

  group('updateSendAs', () {
    final bobOnBehalf = Delegate(id: Id('bob-delegate'), username: DelegationFixtures.bobAddress, sendAs: false);

    test('should update the delegate on my account and show the list re-read with it', () async {
      notifier().show([bob, carol]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();

      expect(repository.updateSendAsCalls, [(DelegationFixtures.aliceAccountId, bob, false)]);
      repository.pendingSendAsUpdates.single.complete([bobOnBehalf, carol]);

      expect(await update, isTrue);
      expect(stateOf().value, [bobOnBehalf, carol]);
      expect(repository.getCalls, isEmpty);
    });

    test('should read the list again when the re-read of the request failed', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.complete(null);

      expect(await update, isTrue);
      await untilRepositoryCalled();
      expect(repository.getCalls, [DelegationFixtures.aliceAccountId]);
      repository.pendingGets.single.complete([bobOnBehalf]);
      await untilRepositoryCalled();

      expect(stateOf().value, [bobOnBehalf]);
    });

    test('should read the list again instead of showing an earlier change that finishes after a later one', () async {
      final carolOnBehalf = Delegate(id: Id('carol-delegate'), username: DelegationFixtures.carolAddress, sendAs: false);
      notifier().show([bob, carol]);
      final bobUpdate = notifier().updateSendAs(session, bob, false);
      final carolUpdate = notifier().updateSendAs(session, carol, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.last.complete([bobOnBehalf, carolOnBehalf]);
      expect(await carolUpdate, isTrue);

      repository.pendingSendAsUpdates.first.complete([bobOnBehalf, carol]);
      expect(await bobUpdate, isTrue);
      await untilRepositoryCalled();

      expect(stateOf().value, [bobOnBehalf, carolOnBehalf]);
      expect(repository.getCalls, [DelegationFixtures.aliceAccountId]);
    });

    test('should read the list again instead of bringing back a delegate removed while the change ran', () async {
      notifier().show([bob, carol]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      notifier().show([bob]);

      repository.pendingSendAsUpdates.single.complete([bobOnBehalf, carol]);
      expect(await update, isTrue);
      await untilRepositoryCalled();
      expect(repository.getCalls, [DelegationFixtures.aliceAccountId]);
      repository.pendingGets.single.complete([bobOnBehalf]);
      await untilRepositoryCalled();

      expect(stateOf().value, [bobOnBehalf]);
    });

    test('should show the change at once, the other delegates kept, while the list is read again', () async {
      notifier().show([bob, carol]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.complete(null);

      expect(await update, isTrue);
      expect(stateOf().value, [bobOnBehalf, carol]);
      expect(notifier().lastUsernames, {DelegationFixtures.bobAddress, DelegationFixtures.carolAddress});
    });

    test('should keep the change on screen when the list read again fails', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.complete(null);
      expect(await update, isTrue);
      await untilRepositoryCalled();

      repository.pendingGets.single.completeError(Exception('boom'));
      await untilRepositoryCalled();

      expect(stateOf(), isA<AsyncData<List<Delegate>>>());
      expect(stateOf().value, [bobOnBehalf]);
    });

    test('should read the list WHEN none was shown yet', () async {
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.complete(null);

      expect(await update, isTrue);
      expect(stateOf(), isA<AsyncLoading<List<Delegate>>>());
      await untilRepositoryCalled();
      expect(repository.getCalls, [DelegationFixtures.aliceAccountId]);
    });

    test('should report a failure, keep the shown list and read it again when the change fails', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.completeError(Exception('refused'));

      expect(await update, isFalse);
      await untilRepositoryCalled();
      expect(stateOf().value, [bob]);
      expect(repository.getCalls, [DelegationFixtures.aliceAccountId]);
    });

    test('should show what the server stored WHEN the change failed after the server took it', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.completeError(Exception('reply lost'));
      expect(await update, isFalse);
      await untilRepositoryCalled();

      repository.pendingGets.single.complete([bobOnBehalf]);
      await untilRepositoryCalled();

      expect(stateOf().value, [bobOnBehalf]);
    });

    test('should show the error with Retry WHEN the read after a failed change fails, since the switch may be wrong', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.completeError(Exception('reply lost'));
      expect(await update, isFalse);
      await untilRepositoryCalled();

      repository.pendingGets.single.completeError(Exception('boom'));
      await untilRepositoryCalled();

      expect(stateOf(), isA<AsyncError<List<Delegate>>>());
    });

    test('should show the error with Retry WHEN a removal re-read is read again and the read after a change fails', () async {
      notifier().show([bob, carol]);
      final listVersion = notifier().listVersion;
      final update = notifier().updateSendAs(session, carol, false);
      await untilRepositoryCalled();
      notifier().showReread(session, null, listVersion: listVersion);
      repository.pendingSendAsUpdates.single.complete(null);
      expect(await update, isTrue);
      await untilRepositoryCalled();

      repository.pendingGets.last.completeError(Exception('boom'));
      await untilRepositoryCalled();

      expect(stateOf(), isA<AsyncError<List<Delegate>>>());
    });

    test('should send nothing and give null WHEN a change of the same delegate is on its way', () async {
      notifier().show([bob]);
      final first = notifier().updateSendAs(session, bob, false);

      expect(await notifier().updateSendAs(session, bob, true), isNull);
      await untilRepositoryCalled();
      expect(repository.updateSendAsCalls, [(DelegationFixtures.aliceAccountId, bob, false)]);
      repository.pendingSendAsUpdates.single.complete([bobOnBehalf]);
      await first;
    });

    test('should mark the delegate as changing only while its change runs', () async {
      notifier().show([bob, carol]);
      final update = notifier().updateSendAs(session, bob, false);

      expect(container.read(delegateSendAsChangesProvider), {bob.id});
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.complete([bobOnBehalf, carol]);
      await update;

      expect(container.read(delegateSendAsChangesProvider), isEmpty);
    });

    test('should let the delegate be changed again WHEN its change failed', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.completeError(Exception('refused'));
      expect(await update, isFalse);

      expect(container.read(delegateSendAsChangesProvider), isEmpty);
      unawaited(notifier().updateSendAs(session, bob, false));
      await untilRepositoryCalled();
      expect(repository.updateSendAsCalls, hasLength(2));
    });

    test('should read the list again instead of a removal re-read WHEN the read after a failed change is still owed', () async {
      notifier().show([bob, carol]);
      final listVersion = notifier().listVersion;
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      repository.pendingSendAsUpdates.single.completeError(Exception('reply lost'));
      expect(await update, isFalse);
      await untilRepositoryCalled();

      notifier().showReread(session, [bob], listVersion: listVersion);
      await untilRepositoryCalled();
      repository.pendingGets.last.complete([bobOnBehalf]);
      await untilRepositoryCalled();

      expect(repository.getCalls, hasLength(2));
      expect(stateOf().value, [bobOnBehalf]);
    });

    test('should show the change WHEN the By me tab is left and opened again before it finishes', () async {
      final tabContainer = ProviderContainer(overrides: [
        delegateRepositoryProvider.overrideWithValue(repository),
      ]);
      addTearDown(tabContainer.dispose);
      final tab = tabContainer.listen(myDelegatesProvider, (_, __) {});
      tabContainer.read(myDelegatesProvider.notifier).show([bob]);
      final update = tabContainer.read(myDelegatesProvider.notifier).updateSendAs(session, bob, false);
      await untilRepositoryCalled();

      tab.close();
      await tabContainer.pump();
      expect(tabContainer.exists(myDelegatesProvider), isTrue);
      tabContainer.listen(myDelegatesProvider, (_, __) {});
      repository.pendingSendAsUpdates.single.complete([bobOnBehalf]);

      expect(await update, isTrue);
      expect(tabContainer.read(myDelegatesProvider).value, [bobOnBehalf]);
    });

    test('should free the list WHEN a change finishes after the By me tab was left', () async {
      final tabContainer = ProviderContainer(overrides: [
        delegateRepositoryProvider.overrideWithValue(repository),
      ]);
      addTearDown(tabContainer.dispose);
      final tab = tabContainer.listen(myDelegatesProvider, (_, __) {});
      tabContainer.read(myDelegatesProvider.notifier).show([bob]);
      final update = tabContainer.read(myDelegatesProvider.notifier).updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      tab.close();
      await tabContainer.pump();

      repository.pendingSendAsUpdates.single.complete([bobOnBehalf]);
      await update;
      await tabContainer.pump();

      expect(tabContainer.exists(myDelegatesProvider), isFalse);
    });

    final finishChanges = <String, FinishChange>{
      'change': (change) => change.complete([bobOnBehalf]),
      'failed change': (change) => change.completeError(Exception('refused')),
    };
    for (final MapEntry(key: outcome, value: finishChange) in finishChanges.entries) {
      test('should drop a $outcome that finishes after another account read the list', () async {
        final load = notifier().load(session);
        await untilRepositoryCalled();
        repository.pendingGets.single.complete([bob]);
        await load;
        final update = notifier().updateSendAs(session, bob, false);
        await untilRepositoryCalled();

        final nextAccountLoad = notifier().load(DelegationFixtures.session(username: DelegationFixtures.carolAddress));
        await untilRepositoryCalled();
        repository.pendingGets.last.complete([carol]);
        await nextAccountLoad;
        finishChange(repository.pendingSendAsUpdates.single);

        expect(await update, isFalse);
        expect(stateOf().value, [carol]);
        expect(repository.getCalls, hasLength(2));
      });
    }

    test('should drop an update that finishes after dispose', () async {
      notifier().show([bob]);
      final update = notifier().updateSendAs(session, bob, false);
      await untilRepositoryCalled();
      container.dispose();
      repository.pendingSendAsUpdates.single.complete([bobOnBehalf]);

      expect(await update, isFalse);
      expect(repository.getCalls, isEmpty);
    });
  });
}
