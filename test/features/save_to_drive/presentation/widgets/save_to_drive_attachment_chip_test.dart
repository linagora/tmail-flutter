import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../notifier/drive_save_session_fakes.dart';

class _FakeSingleEmailController extends Fake implements SingleEmailController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
  @override
  final attachmentsViewState = RxMap<Id, Either<Failure, Success>>({
    Id('blob-1'): Right<Failure, Success>(LoadingState()),
  });
}

class _SvgBundle extends CachingAssetBundle {
  static const _svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>';

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));
}

final _accountId = DelegationFixtures.aliceAccountId;
final _emailId = EmailId(Id('email-1'));
final _scopeKey = DriveSaveScopeKey(accountId: _accountId, anchorId: 'a');

SaveToDriveAvailability _availability() =>
    SaveToDriveAvailability(
      account: ActiveAccount.personal(DelegationFixtures.session()),
      platformUrl: Uri.parse('https://drive.example.com'),
      unsupported: const {},
    );

Attachment _attachment({String blob = 'blob-1', ContentDisposition? disposition}) =>
    Attachment(
      name: 'report.pdf',
      blobId: Id(blob),
      size: UnsignedInt(10),
      disposition: disposition,
    );

Future<void> _pump(
  WidgetTester tester,
  Attachment attachment, {
  bool inScope = true,
  bool settle = true,
  List<Override>? overrides,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides ?? [
        saveToDriveAvailabilityProvider.overrideWithValue(_availability()),
      ],
      child: DefaultAssetBundle(
        bundle: _SvgBundle(),
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizationsDelegate()],
          home: Scaffold(
            body: DriveSaveScope(
              scopeKey: inScope ? _scopeKey : null,
              child: SaveToDriveAttachmentChip(
                attachment: attachment,
                email: PresentationEmail(id: _emailId),
                imagePaths: ImagePaths(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  settle ? await tester.pumpAndSettle() : await tester.pump();
}

void main() {
  _visibilityTests();
  _checkingTests();
  _checkingBlocksSaveTests();
}

void _visibilityTests() {
  testWidgets('eligible attachment in a scope shows the Save action', (tester) async {
    await _pump(tester, _attachment());

    expect(find.byType(LinagoraAttachmentDriveAction), findsOneWidget);
    expect(find.byType(InkWell), findsWidgets);
    expect(find.bySemanticsLabel('Save to Drive'), findsOneWidget);
  });

  testWidgets('no scope hides Save', (tester) async {
    await _pump(tester, _attachment(), inScope: false);

    expect(find.bySemanticsLabel('Save to Drive'), findsNothing);
  });

  testWidgets('inline attachment hides Save', (tester) async {
    await _pump(
      tester,
      _attachment(disposition: ContentDisposition.inline),
    );

    expect(find.bySemanticsLabel('Save to Drive'), findsNothing);
  });

  testWidgets('attachment without a blob hides Save', (tester) async {
    await _pump(
      tester,
      Attachment(name: 'x.pdf', size: UnsignedInt(1)),
    );

    expect(find.bySemanticsLabel('Save to Drive'), findsNothing);
  });

  testWidgets('unavailable Drive hides Save', (tester) async {
    await _pump(tester, _attachment(), overrides: [
      saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability.empty),
    ]);

    expect(find.bySemanticsLabel('Save to Drive'), findsNothing);
  });

  testWidgets('a running download shows progress in place of the file icon', (tester) async {
    Get.put<SingleEmailController>(_FakeSingleEmailController());
    addTearDown(Get.reset);

    await _pump(tester, _attachment(), settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('a reference over 256 characters hides Save', (tester) async {
    await _pump(tester, _attachment(blob: 'b' * 250));

    expect(find.bySemanticsLabel('Save to Drive'), findsNothing);
  });
}

void _checkingTests() {
  testWidgets('tapping while checking queues one save and a LOOKUP hit skips upload', (tester) async {
    final pending = Completer<DriveLookupAnswer>();
    final client = FakeDriveIntentClient()..lookupAnswers.add(pending.future);
    final saveSession = _RecordingSaveSession();
    final blobAccess = FakeUnauthenticatedBlobAccessApi();
    final availability = _availability();
    final attachment = _attachment();
    final saveProvider = driveSaveSessionProvider(_scopeKey);
    await _pump(tester, attachment, overrides: [
      saveToDriveAvailabilityProvider.overrideWithValue(availability),
      saveProvider.overrideWith(() => saveSession),
      driveIntentClientProvider.overrideWithValue(client),
      unauthenticatedBlobAccessApiProvider.overrideWithValue(blobAccess),
      workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
    ]);

    final button = find.byType(LinagoraAttachmentDriveAction);
    final container = ProviderScope.containerOf(tester.element(button));
    _startLookup(container, availability.account!, attachment.blobId!);
    await tester.pump();
    expect(tester.widget<LinagoraAttachmentDriveAction>(button).state, LinagoraAttachmentDriveState.checking);

    // The chip row overlaps the action's centre, so a pointer tap would miss it.
    tester.widget<InkWell>(find.descendant(of: button, matching: find.byType(InkWell))).onTap!();
    await tester.pump();
    expect(saveSession.calls, hasLength(1));
    final target = saveSession.calls.single;
    expect(target.attachment, attachment);
    expect(container.read(saveProvider), {target.blobKey: BlobActivity.queued});
    final reference = client.lookedUp.single.single;
    expect(client.requests, isEmpty);

    pending.complete(DriveLookupAnswered({reference.id: 'file-1'}, const {}));
    await tester.pumpAndSettle();

    expect(saveSession.calls, hasLength(1));
    expect(client.lookedUp, hasLength(1));
    expect(blobAccess.mintedBlobIds, isEmpty);
    expect(client.requests, isEmpty);
    expect(container.read(saveProvider), isEmpty);
    expect(tester.widget<LinagoraAttachmentDriveAction>(button).state, LinagoraAttachmentDriveState.saved);
  });
}

// ADR-0118: "Checking shows while LOOKUP runs for that file and blocks Save."
void _checkingBlocksSaveTests() {
  testWidgets('a tap while checking queues no save and the chip stays checking', (tester) async {
    final pending = Completer<DriveLookupAnswer>();
    final client = FakeDriveIntentClient()..lookupAnswers.add(pending.future);
    final saveSession = _RecordingSaveSession();
    final availability = _availability();
    final attachment = _attachment();
    final saveProvider = driveSaveSessionProvider(_scopeKey);
    await _pump(tester, attachment, overrides: [
      saveToDriveAvailabilityProvider.overrideWithValue(availability),
      saveProvider.overrideWith(() => saveSession),
      driveIntentClientProvider.overrideWithValue(client),
      unauthenticatedBlobAccessApiProvider.overrideWithValue(FakeUnauthenticatedBlobAccessApi()),
      workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
    ]);
    final button = find.byType(LinagoraAttachmentDriveAction);
    final container = ProviderScope.containerOf(tester.element(button));
    _startLookup(container, availability.account!, attachment.blobId!);
    await tester.pump();
    expect(tester.widget<LinagoraAttachmentDriveAction>(button).state, LinagoraAttachmentDriveState.checking);

    // The chip row overlaps the action's centre, so a pointer tap would miss it.
    tester.widget<InkWell>(find.descendant(of: button, matching: find.byType(InkWell))).onTap?.call();
    await tester.pump();

    expect(saveSession.calls, isEmpty);
    expect(container.read(saveProvider), isEmpty);
    expect(tester.widget<LinagoraAttachmentDriveAction>(button).state, LinagoraAttachmentDriveState.checking);

    pending.complete(const DriveLookupAnswered({}, {}));
    await tester.pumpAndSettle();
  });
}

void _startLookup(ProviderContainer container, ActiveAccount account, Id blobId) {
  container.read(activeAccountProvider.notifier).applySession(account.session);
  final provider = driveLookupSessionProvider(_scopeKey);
  // The conversation keeps LOOKUP alive when the queued chip stops watching it.
  container.listen(provider, (_, _) {});
  final target = DriveLookupTarget(
    session: account.session,
    accountId: _accountId,
    emailId: _emailId,
    blobIds: [blobId],
  );
  final lookup = container.read(provider.notifier);
  lookup.register(target);
  unawaited(lookup.ensure(target.emailKey));
}

class _RecordingSaveSession extends DriveSaveSession {
  final calls = <SaveToDriveTarget>[];

  @override
  void saveOne(SaveToDriveTarget target) {
    calls.add(target);
    super.saveOne(target);
  }
}
