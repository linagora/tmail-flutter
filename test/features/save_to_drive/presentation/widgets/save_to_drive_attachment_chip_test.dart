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
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

import '../../../../fixtures/delegation_fixtures.dart';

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
  SaveToDriveAvailability? availability,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        saveToDriveAvailabilityProvider
            .overrideWithValue(availability ?? _availability()),
      ],
      child: DefaultAssetBundle(
        bundle: _SvgBundle(),
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizationsDelegate()],
          home: Scaffold(
            body: DriveSaveScope(
              scopeKey: inScope
                  ? DriveSaveScopeKey(accountId: _accountId, anchorId: 'a')
                  : null,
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
    await _pump(tester, _attachment(), availability: SaveToDriveAvailability.empty);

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
