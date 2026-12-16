import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_drive_results.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_lookup_on_open.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _RecordingLookupSession extends DriveLookupSession {
  static final opened = <DriveLookupTarget>[];

  @override
  void onOpen(DriveLookupTarget target) => opened.add(target);
}

class _SeededResults extends SaveToDriveResultsNotifier {
  _SeededResults(this._seed);

  final Map<String, EmailDriveResults> _seed;

  @override
  Map<String, EmailDriveResults> build() => _seed;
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
    List<Attachment> attachments, {
    PresentationEmail? shown,
    Map<String, EmailDriveResults> results = const {},
  }) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        saveToDriveAvailabilityProvider.overrideWithValue(value),
        driveLookupSessionProvider.overrideWith2((_) => _RecordingLookupSession()),
        saveToDriveResultsProvider.overrideWith(() => _SeededResults(results)),
      ],
      child: MaterialApp(
        home: DriveSaveScope(
          scopeKey: scopeKey,
          child: DriveLookupOnOpen(
            email: shown ?? email,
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

  testWidgets('a save of this session counts as the keyword while the list email lacks it', (tester) async {
    final unkeyworded = PresentationEmail(id: EmailId(Id('email-1')));
    final emailKey = SaveToDriveTarget.emailKeyOf(account.accountId, unkeyworded.id!);

    await pump(tester, availability(), [attachment('blob-1')], shown: unkeyworded, results: {
      emailKey: EmailDriveResults(blobs: {'blob-1': BlobFoundResult('file-1', DateTime.now())}),
    });

    expect(_RecordingLookupSession.opened.single.hasKeyword, isTrue);
  });

  testWidgets('an email without the keyword and without a saved result stays without it', (tester) async {
    await pump(tester, availability(), [attachment('blob-1')], shown: PresentationEmail(id: EmailId(Id('email-1'))));

    expect(_RecordingLookupSession.opened.single.hasKeyword, isFalse);
  });
}
