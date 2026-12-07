import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_view.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/delegation_ended_handler.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/session_reload_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegation_ended_handlers_provider.dart';
import 'package:tmail_ui_user/features/home/domain/state/get_session_state.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';

import '../../../../fixtures/delegated_to_me_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';

class _View implements AccountSwitchView {
  final List<String> calls = [];
  bool failsCloseComposers = false;
  Completer<void>? heldLoad;

  @override
  bool hasOpenComposer = false;

  @override
  Future<int> closeComposers(AccountId endedAccountId) async {
    calls.add('closeComposers');
    if (failsCloseComposers) throw StateError('composers');
    return 0;
  }

  @override
  void blockInput() => calls.add('blockInput');

  @override
  void unblockInput() => calls.add('unblockInput');

  @override
  void clearSelectionAndSearch() => calls.add('clearSelectionAndSearch');

  @override
  Future<void> loadAccount(ActiveAccount account, int switchAttemptId) async {
    calls.add('loadAccount(${account.accountId.id.value})');
    await heldLoad?.future;
  }

  @override
  void catchUpAccount(ActiveAccount account, int switchAttemptId) {
    calls.add('catchUpAccount(${account.accountId.id.value})');
  }
}

void main() {
  final bob = DelegationFixtures.bobAccountId;
  final alice = DelegationFixtures.aliceAccountId;
  late ProviderContainer container;
  late FakeGetSessionInteractor getSessionInteractor;
  late _View view;
  final withoutBob = DelegationFixtures.session(state: 'state-2', listsBob: false);

  setUp(() async {
    getSessionInteractor = FakeGetSessionInteractor();
    Get.put<GetSessionInteractor>(getSessionInteractor);
    view = _View();
    container = ProviderContainer(overrides: [
      delegationEndedHandlersProvider.overrideWith((ref) => const <DelegationEndedHandler>[]),
      dashboardAccountSwitchViewProvider.overrideWithValue(() => view),
    ]);
    DelegationFixtures.turnDelegationOn(container);
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    await container.read(accountSwitchProvider.notifier).switchTo(bob, view);
    view.calls.clear();
    getSessionInteractor.result = Right(GetSessionSuccess(withoutBob));
  });

  tearDown(() {
    container.dispose();
    Get.reset();
  });

  test('loads my mailbox in the dashboard when closing the composers of the revoked one fails', () async {
    view.failsCloseComposers = true;

    await container.read(sessionReloadProvider.notifier).reload();

    // ActiveAccount is mine, so the dashboard must load mine too (ADR-0114: "On failure, cancel or
    // timeout `mine` is shown from cache with the error toast"), not keep the owner's folders and list.
    expect(container.read(activeAccountProvider), ActiveAccount.personal(withoutBob));
    expect(
      view.calls.any((call) => call == 'loadAccount(${alice.id.value})' || call == 'catchUpAccount(${alice.id.value})'),
      isTrue,
      reason: 'calls were ${view.calls}',
    );
  });

  test('reports the error toast when the user cancels the switch back to my mailbox', () async {
    view.heldLoad = Completer<void>();
    final reload = container.read(sessionReloadProvider.notifier).reload();
    await pumpEventQueue();
    expect(view.calls, contains('loadAccount(${alice.id.value})'));

    // The Cancel button of the loading dialog.
    container.read(accountSwitchProvider.notifier).cancel();
    await reload;

    expect(container.read(activeAccountProvider)?.accountId, alice);
    // ADR-0114 §Switching: "A switch to `mine` (toggle off, revocation, ...) ... On failure, cancel or
    // timeout `mine` is shown from cache with the error toast".
    expect(container.read(sessionReloadProvider)?.couldNotReturnToMine, isTrue);
  });
}

