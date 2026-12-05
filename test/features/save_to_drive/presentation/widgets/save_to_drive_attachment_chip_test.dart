import 'dart:convert';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

import '../../../../fixtures/delegation_fixtures.dart';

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
                emailId: _emailId,
                imagePaths: ImagePaths(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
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
}
