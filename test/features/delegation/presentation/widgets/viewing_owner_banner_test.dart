import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_state.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_view.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/viewing_owner_banner.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/recording_app_toast.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:delegation/model/delegated_account.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegated_accounts_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';

import '../../../../fixtures/delegated_to_me_fakes.dart';

class _FakeSwitchView implements AccountSwitchView {
  @override
  bool get hasOpenComposer => false;

  @override
  Future<int> closeComposers(AccountId endedAccountId) async => 0;

  @override
  void blockInput() {}

  @override
  void unblockInput() {}

  @override
  void clearSelectionAndSearch() {}

  @override
  Future<void> loadAccount(account, int switchAttemptId) async {}

  @override
  void catchUpAccount(account, int switchAttemptId) {}
}

class _RecordingSwitchNotifier extends AccountSwitchNotifier {
  final List<AccountId> switchToCalls = [];
  AccountSwitchResult nextResult = const AccountSwitched();

  @override
  AccountSwitchState build() => const AccountSwitchIdle();

  @override
  Future<AccountSwitchResult> switchTo(
    AccountId targetAccountId,
    AccountSwitchView view, {
    bool closesOpenComposer = false,
  }) async {
    switchToCalls.add(targetAccountId);
    return nextResult;
  }
}

Widget _app(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      localizationsDelegates: [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LocalizationService.supportedLocales,
      locale: LocalizationService.defaultLocale,
      home: Scaffold(body: ViewingOwnerBanner()),
    ),
  );
}

void main() {
  late ProviderContainer container;
  late _RecordingSwitchNotifier switchNotifier;
  late RecordingAppToast appToast;

  setUp(() {
    switchNotifier = _RecordingSwitchNotifier();
    appToast = RecordingAppToast();
    container = ProviderContainer(
      overrides: [
        accountSwitchProvider.overrideWith(() => switchNotifier),
        accountSwitchViewFactoryProvider
            .overrideWithValue((_) => _FakeSwitchView()),
        appToastProvider.overrideWithValue(appToast.toast),
      ],
    );
    addTearDown(container.dispose);
  });

  testWidgets('hides when showing mine', (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());

    await tester.pumpWidget(_app(container));
    await tester.pump();

    expect(find.byKey(ViewingOwnerBanner.bannerKey), findsNothing);
  });

  testWidgets('shows the owner address while a delegated mailbox is active',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    container
        .read(activeAccountProvider.notifier)
        .select(DelegationFixtures.bobAccountId);

    await tester.pumpWidget(_app(container));
    await tester.pump();

    final label =
        AppLocalizations().viewingOwnerMailbox(DelegationFixtures.bobAddress);
    expect(find.byKey(ViewingOwnerBanner.bannerKey), findsOneWidget);
    expect(find.text(label), findsOneWidget);
    expect(find.byKey(ViewingOwnerBanner.dismissKey), findsOneWidget);
  });

  testWidgets('names the owner by contact name and takes the avatar initial from it', (tester) async {
    final session = DelegationFixtures.session();
    final named = ProviderContainer(overrides: [
      accountSwitchProvider.overrideWith(() => switchNotifier),
      accountSwitchViewFactoryProvider.overrideWithValue((_) => _FakeSwitchView()),
      appToastProvider.overrideWithValue(appToast.toast),
      contactNameProvider(session, DelegationFixtures.bobAddress).overrideWith((ref) async => 'Robert Stone'),
    ]);
    addTearDown(named.dispose);
    named.read(activeAccountProvider.notifier).applySession(session);
    named.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);

    await tester.pumpWidget(_app(named));
    await tester.pump();
    await tester.pump();

    expect(find.text(AppLocalizations().viewingOwnerMailbox('Robert Stone')), findsOneWidget);
    expect(find.text('R'), findsOneWidget);
  });

  testWidgets('dismiss calls switchTo(mine)', (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    container
        .read(activeAccountProvider.notifier)
        .select(DelegationFixtures.bobAccountId);

    await tester.pumpWidget(_app(container));
    await tester.pump();
    await tester.tap(find.byKey(ViewingOwnerBanner.dismissKey));
    await tester.pumpAndSettle();

    expect(switchNotifier.switchToCalls, [DelegationFixtures.aliceAccountId]);
  });

  testWidgets('dismiss failure toasts return-to-mine copy', (tester) async {
    switchNotifier.nextResult = const AccountSwitchCancelled();
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    container
        .read(activeAccountProvider.notifier)
        .select(DelegationFixtures.bobAccountId);

    await tester.pumpWidget(_app(container));
    await tester.pump();
    await tester.tap(find.byKey(ViewingOwnerBanner.dismissKey));
    await tester.pumpAndSettle();

    expect(
      appToast.errorMessages,
      [AppLocalizations().couldNotReturnToYourMailbox],
    );
  });

  group('send mode tooltip', () {
    late FakeDelegatedAccountRepository delegatedAccounts;

    Finder tooltipSaying(String message) => find.byWidgetPredicate((widget) => widget is Tooltip && widget.message == message);

    Future<void> showBob(WidgetTester tester, Session session) async {
      delegatedAccounts = FakeDelegatedAccountRepository();
      final shown = ProviderContainer(overrides: [
        accountSwitchProvider.overrideWith(() => switchNotifier),
        accountSwitchViewFactoryProvider.overrideWithValue((_) => _FakeSwitchView()),
        appToastProvider.overrideWithValue(appToast.toast),
        getDelegatedAccountsInteractorProvider.overrideWithValue(GetDelegatedAccountsInteractor(delegatedAccounts)),
      ]);
      addTearDown(shown.dispose);
      shown.read(activeAccountProvider.notifier).applySession(session);
      shown.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);
      await tester.pumpWidget(_app(shown));
      await tester.pump();
    }

    Future<void> answerSendAs(WidgetTester tester, bool? sendAs) async {
      delegatedAccounts.pendingLoads.single.complete([
        DelegatedAccount(id: Id('bob-delegation'), username: DelegationFixtures.bobAddress, sendAs: sendAs),
      ]);
      await tester.pump();
    }

    final asOwner = AppLocalizations().delegatedMailboxSendsAs(DelegationFixtures.bobAddress, DelegationFixtures.bobAddress);
    final onBehalf = AppLocalizations().delegatedMailboxSendsOnBehalf(DelegationFixtures.bobAddress, DelegationFixtures.bobAddress);

    testWidgets('SHOULD say emails go out on the owner\'s behalf WHEN the owner only lets me send on their behalf', (tester) async {
      await showBob(tester, DelegationFixtures.withSendAs(DelegationFixtures.session()));
      await answerSendAs(tester, false);

      expect(tooltipSaying(onBehalf), findsOneWidget);
      expect(tooltipSaying(asOwner), findsNothing);
    });

    testWidgets('SHOULD say emails go out as the owner WHEN the owner lets me send as them', (tester) async {
      await showBob(tester, DelegationFixtures.withSendAs(DelegationFixtures.session()));
      await answerSendAs(tester, true);

      expect(tooltipSaying(asOwner), findsOneWidget);
    });

    testWidgets('SHOULD say emails go out as the owner WHILE the right is read', (tester) async {
      await showBob(tester, DelegationFixtures.withSendAs(DelegationFixtures.session()));

      expect(tooltipSaying(asOwner), findsOneWidget);
      await answerSendAs(tester, true);
    });

    testWidgets('SHOULD say emails go out as the owner, without reading my delegations, WHEN the server cannot limit sending', (tester) async {
      await showBob(tester, DelegationFixtures.session());

      expect(tooltipSaying(asOwner), findsOneWidget);
      expect(delegatedAccounts.pendingLoads, isEmpty);
    });
  });
}
