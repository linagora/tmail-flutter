import 'dart:async';

import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/avatar/gradient_circle_avatar_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/switch_label_button_widget.dart';
import 'package:tmail_ui_user/features/base/urgent_exception_handler.dart';
import 'package:tmail_ui_user/features/contact/presentation/widgets/contact_input_tag_item.dart';
import 'package:delegation/model/delegate.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/add_delegates_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/my_delegates_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/delegation/add_delegates/add_delegates_dialog.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';

import '../../../../../fixtures/delegate_fakes.dart';
import '../../../../../fixtures/delegation_fixtures.dart';
import '../../../../../fixtures/recording_app_toast.dart';

/// Stands for an error the app routes as urgent, such as a lost connection or expired credentials.
class _UrgentError implements Exception {}

class _RecordingUrgentExceptionHandler implements UrgentExceptionHandler {
  final List<Exception?> routed = [];

  @override
  bool validateUrgentException(dynamic exception) => exception is _UrgentError;

  @override
  void handleUrgentException({Failure? failure, Exception? exception}) => routed.add(exception);
}

void main() {
  final l10n = AppLocalizations();
  const openButtonLabel = 'open';
  const teamAddress = 'team@domain.tld';

  late ProviderContainer container;
  late FakeDelegateRepository repository;
  late RecordingAppToast appToast;
  late List<AddDelegatesResult> addedResults;
  late List<String> suggestionQueries;
  late int failedAdds;
  Completer<Set<String>>? teamMailboxLookup;
  bool loadTeamMailboxesDuringSearch = false;
  Completer<void>? pendingSearch;

  Future<List<EmailAddress>> loadSuggestions(String query, {int? limit}) async {
    suggestionQueries.add(query);
    await pendingSearch?.future;
    if (loadTeamMailboxesDuringSearch) {
      teamMailboxLookup!.complete({teamAddress});
      await Future<void>.delayed(Duration.zero);
    }
    return [
      EmailAddress('Alice', DelegationFixtures.aliceAddress),
      EmailAddress('Bob', DelegationFixtures.bobAddress),
      EmailAddress('Carol', DelegationFixtures.carolAddress),
      EmailAddress('Erin', 'erin@other-domain.tld'),
      EmailAddress('Team', teamAddress),
    ].where((contact) => contact.email!.contains(query)).toList();
  }

  Delegate delegate(String username) => Delegate(id: Id(username.split('@').first), username: username);

  setUp(() {
    teamMailboxLookup = null;
    loadTeamMailboxesDuringSearch = false;
    pendingSearch = null;
    repository = FakeDelegateRepository();
    appToast = RecordingAppToast();
    addedResults = [];
    suggestionQueries = [];
    failedAdds = 0;
    Get.put(ResponsiveUtils(), permanent: true);
    Get.put(ImagePaths(), permanent: true);
    container = ProviderContainer(overrides: [
      delegateRepositoryProvider.overrideWithValue(repository),
      appToastProvider.overrideWithValue(appToast.toast),
      teamMailboxEmailsProvider.overrideWith((ref, _) => teamMailboxLookup?.future ?? Future.value({teamAddress})),
    ]);
    // Stands in for the section, which keeps the list alive and shows the re-read one.
    container.listen(myDelegatesProvider, (_, __) {});
    container.read(myDelegatesProvider.notifier).show([delegate(DelegationFixtures.carolAddress)]);
  });

  tearDown(() {
    container.dispose();
    Get.reset();
  });

  Finder dialog() => find.byKey(const ValueKey(UiKeys.addDelegatesDialog));
  Finder addressInput() => find.descendant(
        of: find.byKey(const ValueKey(UiKeys.addDelegatesAddressField)),
        matching: find.byType(TextField),
      );
  bool isEnabled(WidgetTester tester, String key) {
    final button = find.descendant(of: find.byKey(ValueKey(key)), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
    return tester.widget<ButtonStyleButton>(button.first).enabled;
  }

  Future<void> openDialog(WidgetTester tester, {String? username, bool sendAsSupported = false}) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: GetMaterialApp(
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: LocalizationService.supportedLocales,
        locale: LocalizationService.defaultLocale,
        home: Scaffold(
          body: Builder(
            builder: (_) => TextButton(
              onPressed: () => AddDelegatesDialog.show(AddDelegatesDialog(
                session: DelegationFixtures.withSendAs(DelegationFixtures.session(
                  username: username ?? DelegationFixtures.aliceAddress
                ), supported: sendAsSupported),
                loadSuggestions: loadSuggestions,
                onDelegatesAdded: addedResults.add,
                onAddFailed: () => failedAdds++,
              )),
              child: const Text(openButtonLabel),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(openButtonLabel));
    await tester.pumpAndSettle();
  }

  Future<void> typeAddress(WidgetTester tester, String address) async {
    await tester.enterText(addressInput(), address);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> tapAdd(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey(UiKeys.addDelegatesSubmitButton)));
    await tester.pump();
  }

  Future<void> replyAdd(WidgetTester tester, AddDelegatesResult result) async {
    repository.pendingAdds.last.complete(result);
    await tester.pumpAndSettle();
  }

  Future<void> searchContacts(WidgetTester tester) async {
    await tester.enterText(addressInput(), 'domain');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
  }

  Finder refusalMessage(String text) => find.descendant(
        of: find.byKey(const ValueKey(UiKeys.addDelegatesRefusalMessage)),
        matching: find.text(text),
      );

  Finder droppedTeamMailboxesMessage() => find.descendant(
        of: find.byKey(const ValueKey(UiKeys.addDelegatesDroppedTeamMailboxesMessage)),
        matching: find.text(l10n.cannotDelegateToTeamMailbox),
      );

  Finder tappableSuggestion(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(InkWell));

  testWidgets('should keep Add disabled until an address is picked', (tester) async {
    await openDialog(tester);

    expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);

    await typeAddress(tester, DelegationFixtures.bobAddress);

    expect(find.text(DelegationFixtures.bobAddress), findsWidgets);
    expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isTrue);
  });

  testWidgets('should refuse my own address under the field and keep the typed text', (tester) async {
    await openDialog(tester);

    await typeAddress(tester, DelegationFixtures.aliceAddress);

    expect(refusalMessage(l10n.cannotDelegateToYourself), findsOneWidget);
    expect(appToast.errorMessages, isEmpty);
    expect(tester.widget<TextField>(addressInput()).controller!.text, DelegationFixtures.aliceAddress);
  });

  testWidgets('should refuse an existing delegate under the field', (tester) async {
    await openDialog(tester);

    await typeAddress(tester, DelegationFixtures.carolAddress);

    expect(refusalMessage(l10n.alreadyHasDelegateAccess(DelegationFixtures.carolAddress)), findsOneWidget);
  });

  testWidgets('should accept an address of another domain when my username has none', (tester) async {
    await openDialog(tester, username: 'alice');

    await typeAddress(tester, 'erin@other-domain.tld');

    expect(find.byKey(const ValueKey(UiKeys.addDelegatesRefusalMessage)), findsNothing);
    expect(appToast.errorMessages, isEmpty);
    expect(
      find.descendant(of: find.byType(Chip), matching: find.text('erin@other-domain.tld')),
      findsOneWidget,
    );
  });

  testWidgets('should suggest other domains when my username has none', (tester) async {
    await openDialog(tester, username: 'alice');

    await searchContacts(tester);

    expect(find.text('Erin'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Carol'), findsNothing);
    expect(find.text('Team'), findsNothing);
  });

  testWidgets('should refuse an address of another domain under the field without a toast', (tester) async {
    await openDialog(tester);

    await typeAddress(tester, 'erin@other-domain.tld');

    expect(refusalMessage(l10n.delegateNotInYourDomain), findsOneWidget);
    expect(appToast.errorMessages, isEmpty);
    expect(find.byType(Chip), findsNothing);
    expect(tester.widget<TextField>(addressInput()).controller!.text, 'erin@other-domain.tld');
  });

  testWidgets('should refuse a team mailbox under the field', (tester) async {
    await openDialog(tester);

    await typeAddress(tester, teamAddress);

    expect(refusalMessage(l10n.cannotDelegateToTeamMailbox), findsOneWidget);
    expect(find.byType(Chip), findsNothing);
  });

  testWidgets('should clear the refusal once the address is edited', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, 'erin@other-domain.tld');

    await tester.enterText(addressInput(), 'erin@');
    await tester.pump();

    expect(find.byKey(const ValueKey(UiKeys.addDelegatesRefusalMessage)), findsNothing);
  });

  testWidgets('should keep the refusal when a chip is removed', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    await typeAddress(tester, teamAddress);

    await tester.tap(find.descendant(of: find.byType(Chip), matching: find.byType(SvgPicture)).last);
    await tester.pumpAndSettle();

    expect(find.byType(Chip), findsNothing);
    expect(refusalMessage(l10n.cannotDelegateToTeamMailbox), findsOneWidget);
  });

  testWidgets('should drop a team mailbox picked while the list loads and show the refusal once it loads', (tester) async {
    teamMailboxLookup = Completer();
    await openDialog(tester);

    await typeAddress(tester, teamAddress);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    expect(find.byType(Chip), findsNWidgets(2));

    teamMailboxLookup!.complete({teamAddress});
    await tester.pumpAndSettle();

    expect(find.descendant(of: find.byType(Chip), matching: find.text(DelegationFixtures.bobAddress)), findsOneWidget);
    expect(find.descendant(of: find.byType(Chip), matching: find.text(teamAddress)), findsNothing);
    expect(droppedTeamMailboxesMessage(), findsOneWidget);
  });

  testWidgets('should keep the refusal of the typed address when the list loads and drops a chip', (tester) async {
    teamMailboxLookup = Completer();
    await openDialog(tester);

    await typeAddress(tester, teamAddress);
    await typeAddress(tester, 'erin@other.tld');

    teamMailboxLookup!.complete({teamAddress});
    await tester.pumpAndSettle();

    expect(find.byType(Chip), findsNothing);
    expect(refusalMessage(l10n.delegateNotInYourDomain), findsOneWidget);
    expect(droppedTeamMailboxesMessage(), findsOneWidget);
  });

  testWidgets('should keep picking when the team mailbox list never loads', (tester) async {
    teamMailboxLookup = Completer();
    await openDialog(tester);

    await typeAddress(tester, DelegationFixtures.bobAddress);

    expect(find.byType(Chip), findsOneWidget);
  });

  testWidgets('should not suggest a team mailbox whose list loads during the contact search', (tester) async {
    teamMailboxLookup = Completer();
    await openDialog(tester);

    loadTeamMailboxesDuringSearch = true;

    await searchContacts(tester);

    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Team'), findsNothing);
  });

  testWidgets('should drop the suggestions of a search that ends after the dialog closed', (tester) async {
    pendingSearch = Completer();
    await openDialog(tester);
    await searchContacts(tester);

    await tester.tap(find.byKey(const ValueKey(UiKeys.addDelegatesCancelButton)));
    await tester.pumpAndSettle();
    pendingSearch!.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey(UiKeys.addDelegatesDialog)), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('should suggest only my domain, without me, a delegate or a team mailbox', (tester) async {
    await openDialog(tester);

    await searchContacts(tester);

    expect(suggestionQueries, ['domain']);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Alice'), findsNothing);
    expect(find.text('Carol'), findsNothing);
    expect(find.text('Erin'), findsNothing);
    expect(find.text('Team'), findsNothing);
  });

  testWidgets('should show a typed address as a chip with an avatar', (tester) async {
    await openDialog(tester);

    await typeAddress(tester, DelegationFixtures.bobAddress);

    final chip = tester.widget<Chip>(find.byType(Chip));
    expect(chip.avatar, isA<GradientCircleAvatarIcon>());
    expect(find.descendant(of: find.byType(Chip), matching: find.text(DelegationFixtures.bobAddress)), findsOneWidget);
  });

  testWidgets('should close, report the result and toast when every address is added', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    final result = AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {});

    await tapAdd(tester);
    await replyAdd(tester, result);

    expect(repository.addCalls, [
      {DelegationFixtures.bobAddress},
    ]);
    expect(addedResults, [result]);
    expect(failedAdds, 0);
    expect(appToast.successMessages, [l10n.delegateHasBeenAdded(DelegationFixtures.bobAddress)]);
    expect(dialog(), findsNothing);
  });

  testWidgets('should not close while the request runs', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);

    await tapAdd(tester);
    await tester.tap(find.byKey(const ValueKey(UiKeys.addDelegatesCancelButton)));
    await tester.tapAt(const Offset(4, 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.binding.handlePopRoute();
    // A closing route would finish within these frames, while the progress indicator never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(dialog(), findsOneWidget);
    expect(find.byType(Chip), findsOneWidget);
    expect(repository.addCalls, hasLength(1));

    await replyAdd(tester, AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));
  });

  testWidgets('should lock the address field while the request runs and unlock it when it fails', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    bool isFieldEnabled() => tester.widget<TextField>(addressInput()).enabled ?? true;
    expect(isFieldEnabled(), isTrue);

    await tapAdd(tester);
    expect(isFieldEnabled(), isFalse);

    repository.pendingAdds.last.completeError(Exception('boom'));
    await tester.pumpAndSettle();
    expect(isFieldEnabled(), isTrue);
  });

  testWidgets('should keep the rejected chip with an error and toast the added ones', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    await typeAddress(tester, 'dave@domain.tld');
    final result = AddDelegatesResult(
      addedUsernames: [DelegationFixtures.bobAddress],
      rejectedUsernames: const {'dave@domain.tld': null},
    );

    await tapAdd(tester);
    await replyAdd(tester, result);

    expect(addedResults, [result]);
    expect(appToast.successMessages, [l10n.delegateHasBeenAdded(DelegationFixtures.bobAddress)]);
    expect(dialog(), findsOneWidget);
    expect(find.text(l10n.someDelegatesCouldNotBeAdded), findsOneWidget);
    expect(find.text('dave@domain.tld'), findsWidgets);
    expect(find.text(DelegationFixtures.bobAddress), findsNothing);
    final chipBorder = tester.widget<Chip>(find.byType(Chip)).shape as RoundedRectangleBorder;
    expect(chipBorder.side.color, AppColor.colorBorderEmailAddressInvalid);
    expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);
  });

  testWidgets('should neither suggest nor accept a delegate added before a partial reject', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    await typeAddress(tester, 'dave@domain.tld');
    await tapAdd(tester);
    await replyAdd(tester, AddDelegatesResult(
      addedUsernames: [DelegationFixtures.bobAddress],
      rejectedUsernames: const {'dave@domain.tld': null},
    ));
    container.read(myDelegatesProvider.notifier).show([
      delegate(DelegationFixtures.bobAddress),
      delegate(DelegationFixtures.carolAddress),
    ]);

    await searchContacts(tester);
    expect(suggestionQueries, ['domain']);
    expect(find.text('Bob'), findsNothing);

    await typeAddress(tester, DelegationFixtures.bobAddress);
    expect(refusalMessage(l10n.alreadyHasDelegateAccess(DelegationFixtures.bobAddress)), findsOneWidget);
  });

  testWidgets('should show no success toast when every address is rejected', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);

    await tapAdd(tester);
    await replyAdd(tester, AddDelegatesResult(
      addedUsernames: const [],
      rejectedUsernames: const {DelegationFixtures.bobAddress: null},
    ));

    expect(appToast.successMessages, isEmpty);
    expect(find.text(l10n.someDelegatesCouldNotBeAdded), findsOneWidget);
  });

  testWidgets('should stay open with the chips and an error toast when the request fails', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);

    await tapAdd(tester);
    repository.pendingAdds.last.completeError(Exception('boom'));
    await tester.pumpAndSettle();

    expect(addedResults, isEmpty);
    expect(failedAdds, 1);
    expect(appToast.errorMessages, [l10n.couldNotAddDelegates]);
    expect(dialog(), findsOneWidget);
    expect(find.byType(Chip), findsOneWidget);
    expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isTrue);
  });

  testWidgets('should leave the error to the urgent handler and not report a failed add when the request fails with an urgent error', (tester) async {
    final urgentHandler = _RecordingUrgentExceptionHandler();
    Get.put<UrgentExceptionHandler>(urgentHandler);
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);

    await tapAdd(tester);
    repository.pendingAdds.last.completeError(_UrgentError());
    await tester.pumpAndSettle();

    expect(urgentHandler.routed, hasLength(1));
    expect(failedAdds, 0);
    expect(appToast.errorMessages, isEmpty);
    expect(dialog(), findsOneWidget);
    expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isTrue);
  });

  testWidgets('should pick a tapped suggestion with its contact name and send its address on Add', (tester) async {
    await openDialog(tester);
    await searchContacts(tester);

    await tester.tap(tappableSuggestion('Bob'));
    await tester.pumpAndSettle();
    await tapAdd(tester);

    final chip = tester.widget<ContactInputTagItem>(find.byType(ContactInputTagItem));
    expect(chip.contact, EmailAddress('Bob', DelegationFixtures.bobAddress));
    expect(repository.addCalls, [
      {DelegationFixtures.bobAddress},
    ]);
    await replyAdd(tester, AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));
  });

  testWidgets('should pick the highlighted suggestion on Enter', (tester) async {
    await openDialog(tester);
    await searchContacts(tester);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final chip = tester.widget<ContactInputTagItem>(find.byType(ContactInputTagItem));
    expect(chip.contact, EmailAddress('Bob', DelegationFixtures.bobAddress));
  });

  testWidgets('should not search contacts below the minimum query length', (tester) async {
    await openDialog(tester);

    await tester.enterText(addressInput(), 'do');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(suggestionQueries, isEmpty);
  });

  testWidgets('should mark an already picked suggestion and not pick it again', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);

    await searchContacts(tester);

    expect(find.text('Bob'), findsOneWidget);
    expect(tappableSuggestion('Bob'), findsNothing);
  });

  testWidgets('should remove a chip with its close icon and disable Add', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);

    await tester.tap(find.descendant(of: find.byType(Chip), matching: find.byType(SvgPicture)).last);
    await tester.pumpAndSettle();

    expect(find.byType(Chip), findsNothing);
    expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);
  });

  group('a typed address not yet a chip', () {
    const daveAddress = 'dave@domain.tld';

    Future<void> typeWithoutEnter(WidgetTester tester, String address) async {
      await tester.enterText(addressInput(), address);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
    }

    testWidgets('should enable Add and be sent on it when no chip exists yet', (tester) async {
      await openDialog(tester);
      await typeWithoutEnter(tester, daveAddress);

      expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isTrue);
      await tapAdd(tester);

      expect(repository.addCalls, [
        {daveAddress},
      ]);
      await replyAdd(tester, AddDelegatesResult(addedUsernames: [daveAddress], rejectedUsernames: const {}));
    });

    testWidgets('should become a chip with the field cleared when Add fails, and be sent once on a retry', (tester) async {
      await openDialog(tester);
      await typeWithoutEnter(tester, daveAddress);

      await tapAdd(tester);
      repository.pendingAdds.last.completeError(Exception('boom'));
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(addressInput()).controller!.text, isEmpty);
      expect(tester.widget<ContactInputTagItem>(find.byType(ContactInputTagItem)).contact, EmailAddress(null, daveAddress));

      await tapAdd(tester);
      expect(repository.addCalls, [
        {daveAddress},
        {daveAddress},
      ]);
      await replyAdd(tester, AddDelegatesResult(addedUsernames: [daveAddress], rejectedUsernames: const {}));
    });

    testWidgets('should keep the text while typing an address that is already a chip', (tester) async {
      await openDialog(tester);
      await typeAddress(tester, daveAddress);

      await typeWithoutEnter(tester, daveAddress);

      expect(tester.widget<TextField>(addressInput()).controller!.text, daveAddress);
    });

    testWidgets('should keep Add disabled for blank text', (tester) async {
      await openDialog(tester);
      await typeWithoutEnter(tester, '   ');

      expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);
    });

    testWidgets('should keep Add disabled for text that is not an address', (tester) async {
      await openDialog(tester);
      await typeWithoutEnter(tester, 'char');

      expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);
    });

    final refusedWhileTyped = <(String, String Function())>[
      ('eve@other.org', () => l10n.delegateNotInYourDomain),
      (DelegationFixtures.aliceAddress, () => l10n.cannotDelegateToYourself),
      (DelegationFixtures.carolAddress, () => l10n.alreadyHasDelegateAccess(DelegationFixtures.carolAddress)),
      (teamAddress, () => l10n.cannotDelegateToTeamMailbox),
    ];
    for (final (address, message) in refusedWhileTyped) {
      testWidgets('should disable Add and show the reason as soon as $address is typed', (tester) async {
        await openDialog(tester);
        await typeAddress(tester, DelegationFixtures.bobAddress);
        await typeWithoutEnter(tester, address);

        expect(refusalMessage(message()), findsOneWidget);
        expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);

        await tapAdd(tester);
        expect(repository.addCalls, isEmpty);
        expect(tester.widget<TextField>(addressInput()).controller!.text, address);
        expect(find.byType(Chip), findsOneWidget);

        await typeWithoutEnter(tester, daveAddress);
        expect(find.byKey(const ValueKey(UiKeys.addDelegatesRefusalMessage)), findsNothing);
        expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isTrue);
      });
    }

    testWidgets('should disable Add and show the reason when the typed address turns out to be a team mailbox', (tester) async {
      teamMailboxLookup = Completer();
      await openDialog(tester);
      await typeAddress(tester, DelegationFixtures.bobAddress);
      await typeWithoutEnter(tester, teamAddress);
      expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isTrue);

      teamMailboxLookup!.complete({teamAddress});
      await tester.pumpAndSettle();

      expect(refusalMessage(l10n.cannotDelegateToTeamMailbox), findsOneWidget);
      expect(isEnabled(tester, UiKeys.addDelegatesSubmitButton), isFalse);
    });

    testWidgets('should send nothing and keep the text when the typed address became a delegate since it was typed', (tester) async {
      await openDialog(tester);
      await typeAddress(tester, DelegationFixtures.bobAddress);
      await typeWithoutEnter(tester, daveAddress);
      container.read(myDelegatesProvider.notifier).show([delegate(daveAddress)]);

      await tapAdd(tester);

      expect(repository.addCalls, isEmpty);
      expect(refusalMessage(l10n.alreadyHasDelegateAccess(daveAddress)), findsOneWidget);
      expect(tester.widget<TextField>(addressInput()).controller!.text, daveAddress);
      expect(find.byType(Chip), findsOneWidget);
    });

    testWidgets('should send the chips on Add when the typed address is already a chip', (tester) async {
      await openDialog(tester);
      await typeAddress(tester, daveAddress);
      await typeWithoutEnter(tester, daveAddress);

      await tapAdd(tester);

      expect(repository.addCalls, [
        {daveAddress},
      ]);
      await replyAdd(tester, AddDelegatesResult(addedUsernames: [daveAddress], rejectedUsernames: const {}));
    });

    testWidgets('should be sent on Add with the chips', (tester) async {
      await openDialog(tester);
      await typeAddress(tester, DelegationFixtures.bobAddress);
      await typeWithoutEnter(tester, daveAddress);

      await tapAdd(tester);

      expect(repository.addCalls, [
        {DelegationFixtures.bobAddress, daveAddress},
      ]);
      await replyAdd(tester, AddDelegatesResult(
        addedUsernames: [DelegationFixtures.bobAddress, daveAddress],
        rejectedUsernames: const {},
      ));
    });

  });

  testWidgets('should count the added delegates in the toast when several are added', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    await typeAddress(tester, 'dave@domain.tld');

    await tapAdd(tester);
    await replyAdd(tester, AddDelegatesResult(
      addedUsernames: [DelegationFixtures.bobAddress, 'dave@domain.tld'],
      rejectedUsernames: const {},
    ));

    expect(appToast.successMessages, [l10n.delegatesHaveBeenAdded(2)]);
    expect(dialog(), findsNothing);
  });

  testWidgets('should lay out the dialog with an 8 radius, 32 side insets and the explanation 40 below a 16-inset header', (tester) async {
    await openDialog(tester);

    final surface = find.descendant(of: dialog(), matching: find.byType(Material)).first;
    final surfaceRect = tester.getRect(surface);
    final shape = tester.widget<Material>(surface).shape! as RoundedRectangleBorder;
    final titleRect = tester.getRect(find.text(l10n.delegateMailboxAccount));
    final explanationRect = tester.getRect(find.text(l10n.addDelegatesExplanation));

    expect(shape.borderRadius, BorderRadius.circular(8));
    expect(titleRect.left - surfaceRect.left, 32);
    expect(explanationRect.left - surfaceRect.left, 32);
    // The title may wrap, so the header row grows from its 40 minimum: 16 above it, 16 below it, then 24 content inset.
    final headerRect = tester.getRect(find.ancestor(of: find.text(l10n.delegateMailboxAccount), matching: find.byType(Row)).first);
    expect(headerRect.top - surfaceRect.top, 16);
    expect(headerRect.height, greaterThanOrEqualTo(40));
    expect(explanationRect.top - headerRect.bottom, 40);
  });

  testWidgets('should outline the focused address field and its label in the brand blue', (tester) async {
    await openDialog(tester);
    final field = find.byKey(const ValueKey(UiKeys.addDelegatesAddressField));

    expect(tester.widget<InputDecorator>(field).isFocused, isFalse);

    await tester.tap(addressInput());
    await tester.pumpAndSettle();

    final decorator = tester.widget<InputDecorator>(field);
    expect(decorator.isFocused, isTrue);
    expect((decorator.decoration.focusedBorder! as OutlineInputBorder).borderSide.color, AppColor.primaryMain);
    expect(decorator.decoration.floatingLabelStyle!.color, AppColor.primaryMain);
  });

  testWidgets('should drop the focus outline and label colour when focus leaves the address field', (tester) async {
    await openDialog(tester);
    final field = find.byKey(const ValueKey(UiKeys.addDelegatesAddressField));
    await tester.tap(addressInput());
    await tester.pumpAndSettle();

    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();

    final decorator = tester.widget<InputDecorator>(field);
    expect(decorator.isFocused, isFalse);
    expect(decorator.decoration.floatingLabelStyle!.color, AppColor.steelGrayA540);
  });

  testWidgets('should send one request on a double click on Add', (tester) async {
    await openDialog(tester);
    await typeAddress(tester, DelegationFixtures.bobAddress);
    final add = tester.getCenter(find.byKey(const ValueKey(UiKeys.addDelegatesSubmitButton)));

    await tester.tapAt(add);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tapAt(add);
    await tester.pump();

    expect(repository.addCalls, hasLength(1));
    await replyAdd(tester, AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));
  });

  group('send as me', () {
    const sendAsSwitch = ValueKey(UiKeys.addDelegatesSendAsSwitch);

    SwitchLabelButtonWidget switchWidget(WidgetTester tester) => tester.widget<SwitchLabelButtonWidget>(find.byKey(sendAsSwitch));

    Future<void> tapSwitch(WidgetTester tester) async {
      await tester.tap(find.descendant(of: find.byKey(sendAsSwitch), matching: find.byType(InkWell)));
      await tester.pumpAndSettle();
    }

    testWidgets('should show no switch when the server cannot limit delegates to sending on my behalf', (tester) async {
      await openDialog(tester);

      expect(find.byKey(sendAsSwitch), findsNothing);
      expect(find.text(l10n.delegatesCanSendAsYou), findsNothing);
    });

    testWidgets('should start on with the helper saying they can send as me', (tester) async {
      await openDialog(tester, sendAsSupported: true);

      expect(switchWidget(tester).isActive, isTrue);
      expect(find.text(l10n.delegatesCanSendAsYou), findsOneWidget);
      expect(find.text(l10n.delegatesCanSendOnlyOnYourBehalf), findsNothing);
    });

    testWidgets('should switch the helper and send sendAs false once turned off', (tester) async {
      await openDialog(tester, sendAsSupported: true);
      await tapSwitch(tester);

      expect(switchWidget(tester).isActive, isFalse);
      expect(find.text(l10n.delegatesCanSendOnlyOnYourBehalf), findsOneWidget);

      await typeAddress(tester, DelegationFixtures.bobAddress);
      await tapAdd(tester);
      await replyAdd(tester, AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));

      expect(repository.addSendAs, [false]);
    });

    testWidgets('should send sendAs true when left on', (tester) async {
      await openDialog(tester, sendAsSupported: true);
      await typeAddress(tester, DelegationFixtures.bobAddress);
      await tapAdd(tester);
      await replyAdd(tester, AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));

      expect(repository.addSendAs, [true]);
    });

    testWidgets('should lock the switch while the request runs', (tester) async {
      await openDialog(tester, sendAsSupported: true);
      await typeAddress(tester, DelegationFixtures.bobAddress);
      await tapAdd(tester);

      expect(switchWidget(tester).onSwitchAction, isNull);
      repository.pendingAdds.last.completeError(Exception('boom'));
      await tester.pumpAndSettle();
      expect(switchWidget(tester).onSwitchAction, isNotNull);
    });

    testWidgets('should read as a toggled switch to screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await openDialog(tester, sendAsSupported: true);

      expect(
        tester.getSemantics(find.byKey(sendAsSwitch)),
        isSemantics(label: l10n.sendAsMe, hasToggledState: true, isToggled: true, isEnabled: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });
}
