import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_portal/flutter_portal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/keyboard/keyboard_handler_wrapper.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/shown_account_input_block_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switch_failure_toast.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/standalone_account_avatar_menu.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/profile_setting/profile_setting_action_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/shown_account_input_blocker.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/profile_setting_icon.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/profile_setting_menu_overlay.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';

import '../../../../fixtures/account_switch_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/recording_app_toast.dart';

Widget _app(ProviderContainer container, {required Widget child}) {
  return UncontrolledProviderScope(
    container: container,
    child: Portal(
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: LocalizationService.supportedLocales,
        locale: LocalizationService.defaultLocale,
        // Anchor top-right so the portal menu stays on-screen (LTR opens leftward).
        home: Scaffold(
          body: Align(alignment: Alignment.topRight, child: child),
        ),
      ),
    ),
  );
}

Finder get _avatarDetector => find.descendant(
      of: find.byKey(const ValueKey(UiKeys.userAvatar)),
      matching: find.byType(FocusableActionDetector),
    );

FocusNode _avatarFocusNode(WidgetTester tester) =>
    tester.widget<FocusableActionDetector>(_avatarDetector).focusNode!;

BoxBorder? _avatarFocusRing(WidgetTester tester) {
  final detector = _avatarDetector;
  final ring = tester.widget<DecoratedBox>(
    find.descendant(of: detector, matching: find.byType(DecoratedBox)).first,
  );
  return (ring.decoration as BoxDecoration).border;
}

StandaloneAccountAvatarMenu _menu({
  List<ProfileSettingActionType>? settingActionTypes,
  OnProfileSettingActionTypeClick? onProfileSettingActionTypeClick,
}) =>
    StandaloneAccountAvatarMenu(
      ownEmailAddress: DelegationFixtures.aliceAddress,
      settingActionTypes: settingActionTypes ??
          ProfileSettingActionType.shown(canOpenSettings: true),
      onProfileSettingActionTypeClick: onProfileSettingActionTypeClick ?? (_) {},
    );

void main() {
  late ProviderContainer container;
  late RecordingAccountSwitchNotifier switchNotifier;
  late RecordingAppToast appToast;

  setUp(() {
    switchNotifier = RecordingAccountSwitchNotifier();
    appToast = RecordingAppToast();
    container = ProviderContainer(
      overrides: [
        accountSwitchProvider.overrideWith(() => switchNotifier),
        accountSwitchViewFactoryProvider
            .overrideWithValue((_) => FakeAccountSwitchView()),
        appToastProvider.overrideWithValue(appToast.toast),
      ],
    );
    addTearDown(container.dispose);
  });

  testWidgets('falls back to the profile menu when delegation is off',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();

    expect(find.byType(ProfileSettingIcon), findsOneWidget);
    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsNothing);
  });

  testWidgets('opens the account menu with mine and delegated rows',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();

    expect(find.byType(ProfileSettingIcon), findsNothing);
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    final l10n = AppLocalizations();
    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsOneWidget);
    expect(find.text(l10n.yourMailbox), findsOneWidget);
    expect(find.text(l10n.delegatedToYou), findsOneWidget);
    expect(
      find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
      findsOneWidget,
    );
    expect(find.text(DelegationFixtures.bobAddress), findsOneWidget);
    expect(find.byKey(LinagoraAccountMenuActions.manageKey), findsOneWidget);
    expect(find.byKey(LinagoraAccountMenuActions.signOutKey), findsOneWidget);
  });

  testWidgets('Esc closes the open account menu', (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();
    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsNothing);
  });

  testWidgets('Esc closes a menu opened over a focused shortcut handler and never reaches its shortcuts',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    final shortcutFocus = FocusNode();
    addTearDown(shortcutFocus.dispose);
    final shortcutKeys = <LogicalKeyboardKey>[];
    await tester.pumpWidget(_app(
      container,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _menu(),
        KeyboardHandlerWrapper(
          focusNode: shortcutFocus,
          onKeyDownEventAction: (event) => shortcutKeys.add(event.logicalKey),
          child: const SizedBox.square(dimension: 100),
        ),
      ]),
    ));
    await tester.pump();
    expect(shortcutFocus.hasPrimaryFocus, isTrue);
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsNothing);
    expect(shortcutKeys, isEmpty);
    expect(_avatarFocusNode(tester).hasPrimaryFocus, isTrue);
  });

  testWidgets('a mouse tap outside the menu closes it and gives the focus back to the shortcut handler',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    final shortcutFocus = FocusNode();
    addTearDown(shortcutFocus.dispose);
    final shortcutKeys = <LogicalKeyboardKey>[];
    await tester.pumpWidget(_app(
      container,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _menu(),
        KeyboardHandlerWrapper(
          focusNode: shortcutFocus,
          onKeyDownEventAction: (event) => shortcutKeys.add(event.logicalKey),
          child: const SizedBox.square(dimension: 100),
        ),
      ]),
    ));
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey(UiKeys.userAvatar)),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(shortcutFocus.hasFocus, isFalse);

    await tester.tapAt(const Offset(10, 590), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);

    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsNothing);
    expect(shortcutFocus.hasPrimaryFocus, isTrue);
    expect(shortcutKeys, [LogicalKeyboardKey.keyN]);
  });

  for (final (name, key) in [
    ('Enter', LogicalKeyboardKey.enter),
    ('Space', LogicalKeyboardKey.space),
  ]) {
    testWidgets('$name on the focused avatar opens the account menu',
        (tester) async {
      container
          .read(activeAccountProvider.notifier)
          .applySession(DelegationFixtures.session());
      DelegationFixtures.turnDelegationOn(container);
      await tester.pumpWidget(_app(container, child: _menu()));
      await tester.pump();
      _avatarFocusNode(tester).requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();

      expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsOneWidget);
    });
  }

  testWidgets('the keyboard-focused avatar shows a focus ring that goes away on blur',
      (tester) async {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    expect(_avatarFocusRing(tester), isNull);

    _avatarFocusNode(tester).requestFocus();
    await tester.pump();
    expect(_avatarFocusRing(tester), isNotNull);

    _avatarFocusNode(tester).unfocus();
    await tester.pump();
    expect(_avatarFocusNode(tester).hasFocus, isFalse);
    await tester.pump();
    expect(_avatarFocusRing(tester), isNull);
  });

  testWidgets('the web Enter intent on the focused avatar opens the account menu',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    _avatarFocusNode(tester).requestFocus();
    await tester.pump();

    Actions.invoke(_avatarFocusNode(tester).context!, const ButtonActivateIntent());
    await tester.pumpAndSettle();

    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsOneWidget);
  });

  testWidgets('the stacked avatar of a shown delegated mailbox takes the focus back on Esc',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    container
        .read(activeAccountProvider.notifier)
        .select(DelegationFixtures.bobAccountId);
    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byType(LinagoraStackedAvatars), findsOneWidget);
    expect(_avatarFocusNode(tester).hasPrimaryFocus, isTrue);
  });

  testWidgets('Esc does nothing to a closed account menu', (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.escape);

    expect(handled, isFalse);
    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsNothing);
  });

  testWidgets('Esc is left to others once the menu is gone while open',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(container, child: const SizedBox()));

    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.escape);

    expect(handled, isFalse);
  });

  for (final (actionKey, actionType) in [
    (LinagoraAccountMenuActions.manageKey, ProfileSettingActionType.manageAccount),
    (LinagoraAccountMenuActions.signOutKey, ProfileSettingActionType.signOut),
  ]) {
    testWidgets('choosing $actionType closes the account menu and reports it',
        (tester) async {
      container
          .read(activeAccountProvider.notifier)
          .applySession(DelegationFixtures.session());
      DelegationFixtures.turnDelegationOn(container);
      final clicked = <ProfileSettingActionType>[];

      await tester.pumpWidget(_app(
        container,
        child: _menu(onProfileSettingActionTypeClick: clicked.add),
      ));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(actionKey));
      await tester.pumpAndSettle();

      expect(clicked, [actionType]);
      expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsNothing);
    });
  }

  testWidgets('the account menu and its outside-tap barrier take the clicks above a web composer editor',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    expect(find.byType(PointerInterceptor), findsNothing);

    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
        matching: find.byType(PointerInterceptor),
      ),
      findsOneWidget,
    );
    // One interceptor around the whole overlay, the outside-tap barrier included.
    expect(find.byType(PointerInterceptor), findsOneWidget);
  });

  testWidgets('hides Manage and keeps Sign out while a delegated mailbox is shown',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    container
        .read(activeAccountProvider.notifier)
        .select(DelegationFixtures.bobAccountId);

    await tester.pumpWidget(
      _app(
        container,
        child: _menu(
          settingActionTypes:
              ProfileSettingActionType.shown(canOpenSettings: false),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    final l10n = AppLocalizations();
    expect(find.text(l10n.manage_account), findsNothing);
    expect(find.byKey(LinagoraAccountMenuActions.manageKey), findsNothing);
    expect(find.byKey(LinagoraAccountMenuActions.signOutKey), findsOneWidget);
    expect(find.text(l10n.sign_out), findsOneWidget);
  });

  testWidgets('puts the owner avatar on top of mine while a delegated mailbox is shown',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    container
        .read(activeAccountProvider.notifier)
        .select(DelegationFixtures.bobAccountId);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();

    final avatars = tester
        .widget<LinagoraStackedAvatars>(find.byType(LinagoraStackedAvatars))
        .avatars;
    expect(avatars, hasLength(2));
    expect(
      find.descendant(of: find.byWidget(avatars.first), matching: find.text('B')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byWidget(avatars.last), matching: find.text('A')),
      findsOneWidget,
    );
  });

  testWidgets('selecting a delegated row calls switchTo with that account',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
    );
    await tester.pumpAndSettle();

    expect(switchNotifier.switchToCalls, [DelegationFixtures.bobAccountId]);
  });

  testWidgets('the avatar does not take the focus back while the switch blocks input, nor after it',
      (tester) async {
    final load = Completer<void>();
    late final ProviderContainer switchContainer;
    switchContainer = ProviderContainer(
      overrides: [
        accountSwitchViewFactoryProvider.overrideWithValue(
          (_) => _InputBlockingSwitchView(switchContainer, load.future),
        ),
        appToastProvider.overrideWithValue(appToast.toast),
      ],
    );
    addTearDown(switchContainer.dispose);
    switchContainer
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(switchContainer);

    await tester.pumpWidget(
      _app(switchContainer, child: ShownAccountInputBlocker(child: _menu())),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
    );
    await tester.pumpAndSettle();

    expect(switchContainer.read(accountSwitchProvider).isSwitching, isTrue);
    expect(_avatarFocusNode(tester).hasFocus, isFalse);

    load.complete();
    await tester.pumpAndSettle();

    expect(switchContainer.read(accountSwitchProvider).isSwitching, isFalse);
    expect(_avatarFocusNode(tester).hasFocus, isFalse);
  });

  testWidgets('toasts when switchTo fails after a menu select', (tester) async {
    switchNotifier.nextResult =
        AccountSwitchFailed(Exception('load'), StackTrace.current);
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
    );
    await tester.pumpAndSettle();

    expect(
      appToast.errorMessages,
      [
        AppLocalizations()
            .couldNotOpenOwnerMailbox(DelegationFixtures.bobAddress),
      ],
    );
  });

  testWidgets('toasts close-composer copy when switch is refused',
      (tester) async {
    switchNotifier.nextResult =
        const AccountSwitchRefused(AccountSwitchRefusal.composerOpen);
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
    );
    await tester.pumpAndSettle();

    expect(
      appToast.errorMessages,
      [AppLocalizations().closeComposerBeforeSwitchingAccounts],
    );
  });

  testWidgets('heads the account menu with the shown owner contact name and the address below',
      (tester) async {
    container.dispose();
    container = ProviderContainer(overrides: [
      accountSwitchProvider.overrideWith(() => switchNotifier),
      accountSwitchViewFactoryProvider.overrideWithValue((_) => FakeAccountSwitchView()),
      contactNameProvider(DelegationFixtures.session(), DelegationFixtures.aliceAddress)
          .overrideWith((ref) async => 'Alice Archer'),
    ]);
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    final header = tester.widget<LinagoraAccountMenuHeader>(find.byType(LinagoraAccountMenuHeader));
    expect(header.name, 'Alice Archer');
    expect(header.email, DelegationFixtures.aliceAddress);
  });

  testWidgets('heads the account menu with the shown owner address alone when no contact has it',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    final header = tester.widget<LinagoraAccountMenuHeader>(find.byType(LinagoraAccountMenuHeader));
    expect(header.name, DelegationFixtures.aliceAddress);
    expect(header.email, isNull);
  });

  testWidgets('copying the shown address toasts through the app toast provider',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);

    await tester.pumpWidget(_app(container, child: _menu()));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(LinagoraAccountMenuHeader.copyKey));
    await tester.pump();

    expect(
      appToast.successMessages,
      [AppLocalizations().email_address_copied_to_clipboard],
    );
  });

  testWidgets('a failed switch to an account the session no longer lists toasts its id',
      (tester) async {
    switchNotifier.nextResult = const AccountSwitchTimedOut();
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    final unlistedAccountId = AccountId(Id('unlisted-account'));
    late BuildContext capturedContext;
    late WidgetRef capturedRef;

    await tester.pumpWidget(_app(
      container,
      child: Consumer(builder: (context, ref, _) {
        capturedContext = context;
        capturedRef = ref;
        return const SizedBox.shrink();
      }),
    ));
    await tester.pump();
    await switchShownAccountOrToastFailure(
      context: capturedContext,
      ref: capturedRef,
      shown: container.read(activeAccountProvider)!,
      targetAccountId: unlistedAccountId,
    );

    expect(switchNotifier.switchToCalls, [unlistedAccountId]);
    expect(
      appToast.errorMessages,
      [AppLocalizations().couldNotOpenOwnerMailbox('unlisted-account')],
    );
  });
}

/// Blocks input the way the dashboard does, and loads until [_load] completes.
class _InputBlockingSwitchView extends FakeAccountSwitchView {
  final ProviderContainer _container;
  final Future<void> _load;

  _InputBlockingSwitchView(this._container, this._load);

  @override
  void blockInput() => _container.read(shownAccountInputBlockProvider.notifier).block();

  @override
  void unblockInput() => _container.read(shownAccountInputBlockProvider.notifier).unblock();

  @override
  Future<void> loadAccount(account, int switchAttemptId) => _load;
}
