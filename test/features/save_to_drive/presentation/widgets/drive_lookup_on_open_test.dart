import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_lookup_on_open.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _RecordingLookupSession extends DriveLookupSession {
  static final opened = <DriveLookupTarget>[];

  @override
  void onOpen(DriveLookupTarget target) => opened.add(target);
}

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final scopeKey = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final email = PresentationEmail(
    id: EmailId(Id('email-1')),
    keywords: {savedToDriveKeyword: true},
  );

  SaveToDriveAvailability availability({bool lookup = true}) => SaveToDriveAvailability(
        account: account,
        platformUrl: lookup ? Uri.https('drive.example.com') : null,
        unsupported: const {},
      );

  Attachment attachment(String blobId) =>
      Attachment(name: 'a.pdf', blobId: Id(blobId), size: UnsignedInt(1));

  Future<void> pump(
    WidgetTester tester,
    SaveToDriveAvailability value,
    List<Attachment> attachments,
  ) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        saveToDriveAvailabilityProvider.overrideWithValue(value),
        driveLookupSessionProvider.overrideWith2((_) => _RecordingLookupSession()),
      ],
      child: MaterialApp(
        home: DriveSaveScope(
          scopeKey: scopeKey,
          child: DriveLookupOnOpen(
            email: email,
            attachments: attachments,
            child: const SizedBox(),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  setUp(_RecordingLookupSession.opened.clear);

  testWidgets('a reference Drive cannot take does not stop the others from being asked', (tester) async {
    await pump(tester, availability(), [attachment('x' * 250), attachment('blob-2')]);

    expect(_RecordingLookupSession.opened.single.blobIds, [Id('blob-2')]);
  });

  testWidgets('turning Save to Drive off and on again asks again', (tester) async {
    await pump(tester, availability(), [attachment('blob-1')]);
    await pump(tester, availability(lookup: false), [attachment('blob-1')]);
    await pump(tester, availability(), [attachment('blob-1')]);

    expect(_RecordingLookupSession.opened, hasLength(2));
  });

  testWidgets('a rebuild of the same email does not ask again', (tester) async {
    await pump(tester, availability(), [attachment('blob-1')]);
    await pump(tester, availability(), [attachment('blob-1')]);

    expect(_RecordingLookupSession.opened, hasLength(1));
  });
}
