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
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switch_failure_toast.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/standalone_account_avatar_menu.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/profile_setting/profile_setting_action_type.dart';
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

FocusNode _avatarFocusNode(WidgetTester tester) => tester
    .widget<FocusableActionDetector>(find.ancestor(
      of: find.byKey(const ValueKey(UiKeys.userAvatar)),
      matching: find.byType(FocusableActionDetector),
    ))
    .focusNode!;

BoxBorder? _avatarFocusRing(WidgetTester tester) {
  final detector = find.ancestor(
    of: find.byKey(const ValueKey(UiKeys.userAvatar)),
    matching: find.byType(FocusableActionDetector),
  );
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
    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsNothing);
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
    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsOneWidget);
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
    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsNothing);
  });

  testWidgets('Esc closes the open account menu and moves the focus from the search to the avatar',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    final searchFocus = FocusNode();
    addTearDown(searchFocus.dispose);
    final searchController = TextEditingController(text: 'query');
    addTearDown(searchController.dispose);
    await tester.pumpWidget(_app(
      container,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _menu(),
        SizedBox(
          width: 200,
          child: TextField(focusNode: searchFocus, controller: searchController),
        ),
      ]),
    ));
    await tester.pump();
    searchFocus.requestFocus();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();
    expect(searchFocus.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsNothing);
    expect(_avatarFocusNode(tester).hasPrimaryFocus, isTrue);
    expect(searchFocus.hasFocus, isFalse);
    expect(searchController.text, 'query');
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

      expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsOneWidget);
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

    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsOneWidget);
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
    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsNothing);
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
      expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsNothing);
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

    expect(find.byKey(const ValueKey(UiKeys.accountSwitcherMenu)), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
        matching: find.byType(PointerInterceptor),
      ),
      findsOneWidget,
    );
    expect(find.byType(PointerInterceptor), findsNWidgets(2));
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

  testWidgets('selecting a delegated row releases the focus of the shown mailbox',
      (tester) async {
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    DelegationFixtures.turnDelegationOn(container);
    final searchFocus = FocusNode();
    addTearDown(searchFocus.dispose);

    await tester.pumpWidget(_app(
      container,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _menu(),
        SizedBox(width: 200, child: TextField(focusNode: searchFocus)),
      ]),
    ));
    await tester.pump();
    searchFocus.requestFocus();
    await tester.tap(find.byKey(const ValueKey(UiKeys.userAvatar)));
    await tester.pumpAndSettle();
    expect(searchFocus.hasFocus, isTrue);

    await tester.tap(
      find.byKey(LinagoraAccountMenu.itemKey(DelegationFixtures.bobAccountId)),
    );
    await tester.pumpAndSettle();

    expect(searchFocus.hasFocus, isFalse);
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
