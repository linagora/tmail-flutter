import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_conversation_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _FakeDashboard extends Fake implements MailboxDashBoardController {
  @override
  final selectedEmail = Rxn<PresentationEmail>();
  @override
  final accountId = Rxn<AccountId>();
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

final _available = SaveToDriveAvailability(
  account: ActiveAccount.personal(DelegationFixtures.session()),
  platformUrl: Uri.parse('https://drive.example.com'),
  unsupported: const {},
);

PresentationEmail _email(String id) => PresentationEmail(id: EmailId(Id(id)));

void main() {
  late _FakeDashboard dashboard;
  DriveSaveScopeKey? seen;

  setUp(() {
    Get.reset();
    dashboard = Get.put<MailboxDashBoardController>(_FakeDashboard()) as _FakeDashboard;
    // The personal mailbox: the scope must ignore it and follow the shown account.
    dashboard.accountId.value = DelegationFixtures.bobAccountId;
    seen = null;
  });

  tearDown(Get.reset);

  late ProviderContainer container;

  Future<void> pump(WidgetTester tester, {SaveToDriveAvailability? availability}) {
    container = ProviderContainer(
      overrides: [
        saveToDriveAvailabilityProvider.overrideWithValue(availability ?? _available),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(activeAccountProvider.notifier)
        .applySession(DelegationFixtures.session());
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: DriveSaveConversationScope(
            child: Builder(builder: (context) {
              seen = DriveSaveScope.maybeOf(context);
              return const SizedBox();
            }),
          ),
        ),
      ),
    );
  }

  testWidgets('selected email gives the scope its key', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);

    expect(seen, DriveSaveScopeKey(accountId: DelegationFixtures.aliceAccountId, anchorId: 'e1'));
  });

  testWidgets('the scope keeps the asked emails of the shown email alive', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    container.read(driveLookupAskedProvider(seen!).notifier).mark('email-key');
    await tester.pump();

    expect(container.read(driveLookupAskedProvider(seen!)), {'email-key'});
  });

  testWidgets('no selected email gives no key', (tester) async {
    await pump(tester);

    expect(seen, isNull);
  });

  testWidgets('selecting another email changes the key', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    dashboard.selectedEmail.value = _email('e2');
    await tester.pump();

    expect(seen?.anchorId, 'e2');
  });

  testWidgets('clearing the selection removes the key', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    dashboard.selectedEmail.value = null;
    await tester.pump();

    expect(seen, isNull);
  });

  testWidgets('availability does not change the key, so it cannot cut a save', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester, availability: SaveToDriveAvailability.empty);

    expect(seen?.anchorId, 'e1');
  });

  testWidgets('switching the shown account changes the key', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    expect(container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId), isTrue);
    await tester.pump();

    expect(seen?.accountId, DelegationFixtures.bobAccountId);
    expect(seen?.anchorId, 'e1');
  });

  testWidgets('remounting the scope keeps a key for the same email', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);

    expect(seen?.anchorId, 'e1');
  });

  testWidgets('the scope keeps the session of the shown email alive', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    await tester.pump();

    expect(container.exists(driveSaveSessionProvider(seen!)), isTrue);
  });

  testWidgets('a selection changed while a frame builds is applied after it', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    container = ProviderContainer(
      overrides: [saveToDriveAvailabilityProvider.overrideWithValue(_available)],
    );
    addTearDown(container.dispose);
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    var changed = false;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: DriveSaveConversationScope(
            child: Builder(builder: (context) {
              seen = DriveSaveScope.maybeOf(context);
              if (!changed) {
                changed = true;
                dashboard.selectedEmail.value = _email('e2');
              }
              return const SizedBox();
            }),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(seen?.anchorId, 'e2');
  });

  testWidgets('the save session lives while its email is shown and ends when it is left', (tester) async {
    dashboard.selectedEmail.value = _email('e1');
    await pump(tester);
    final session = driveSaveSessionProvider(seen!);

    await tester.pump();
    expect(container.exists(session), isTrue);

    dashboard.selectedEmail.value = _email('e2');
    await tester.pump();
    await tester.pump();

    expect(container.exists(session), isFalse);
  });
}
