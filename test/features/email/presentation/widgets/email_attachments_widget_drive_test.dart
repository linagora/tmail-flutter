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
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/attachment_item_widget.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_attachments_widget.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:model/email/presentation_email.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _IdleController extends Fake implements SingleEmailController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
  @override
  final attachmentsViewState = RxMap<Id, Either<Failure, Success>>();
}

class _SvgBundle extends CachingAssetBundle {
  static const _svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>';

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));
}

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final available = SaveToDriveAvailability(
    account: account,
    platformUrl: Uri.https('drive.example.com'),
    unsupported: const {},
  );
  final attachment = Attachment(name: 'report.pdf', blobId: Id('blob-1'), size: UnsignedInt(10));

  setUp(() {
    Get.put<ImagePaths>(ImagePaths());
    Get.put<ResponsiveUtils>(ResponsiveUtils());
    Get.put<SingleEmailController>(_IdleController());
  });

  tearDown(Get.reset);

  Future<void> pump(
    WidgetTester tester, {
    required Size size,
    PresentationEmail? email,
    bool inScope = true,
    SaveToDriveAvailability? availability,
    List<Attachment>? attachments,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        saveToDriveAvailabilityProvider.overrideWithValue(availability ?? available),
      ],
      child: DefaultAssetBundle(
        bundle: _SvgBundle(),
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizationsDelegate()],
          home: Scaffold(
            body: SingleChildScrollView(
              child: DriveSaveScope(
                scopeKey: inScope
                    ? DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1')
                    : null,
                child: EmailAttachmentsWidget(
                  attachments: attachments ?? [attachment],
                  responsiveUtils: ResponsiveUtils(),
                  imagePaths: ImagePaths(),
                  email: email,
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  final shownEmail = PresentationEmail(id: EmailId(Id('email-1')));

  for (final (name, size) in [('narrow', const Size(400, 800)), ('wide', const Size(1200, 800))]) {
    group('$name layout', () {
      testWidgets('an email with Drive available shows the Save chip', (tester) async {
        await pump(tester, size: size, email: shownEmail);

        expect(find.byType(SaveToDriveAttachmentChip), findsOneWidget);
        expect(find.byType(AttachmentItemWidget), findsNothing);
      });

      testWidgets('without an email ID the plain item stays', (tester) async {
        await pump(tester, size: size);

        expect(find.byType(SaveToDriveAttachmentChip), findsNothing);
        expect(find.byType(AttachmentItemWidget), findsOneWidget);
      });

      testWidgets('without Drive the plain item stays', (tester) async {
        await pump(tester, size: size, email: shownEmail, availability: SaveToDriveAvailability.empty);

        expect(find.byType(SaveToDriveAttachmentChip), findsNothing);
        expect(find.byType(AttachmentItemWidget), findsOneWidget);
      });

      testWidgets('outside a conversation scope the plain item stays', (tester) async {
        await pump(tester, size: size, email: shownEmail, inScope: false);

        expect(find.byType(SaveToDriveAttachmentChip), findsNothing);
        expect(find.byType(AttachmentItemWidget), findsOneWidget);
      });

      testWidgets('two attachments put Save all in the header', (tester) async {
        await pump(tester, size: size, email: shownEmail, attachments: [
          attachment,
          Attachment(name: 'notes.txt', blobId: Id('blob-2'), size: UnsignedInt(5)),
        ]);

        expect(find.byTooltip('Save all to Drive'), findsOneWidget);
      });
    });
  }

  testWidgets('narrow chips of different name lengths start on the same left edge', (tester) async {
    await pump(tester, size: const Size(400, 800), email: shownEmail, attachments: [
      Attachment(name: 'a-very-long-attachment-name-report.pdf', blobId: Id('blob-1'), size: UnsignedInt(10)),
      Attachment(name: 'a.ics', blobId: Id('blob-2'), size: UnsignedInt(10)),
    ]);

    final chips = find.byType(SaveToDriveAttachmentChip);
    expect(chips, findsNWidgets(2));
    expect(tester.getTopLeft(chips.at(1)).dx, tester.getTopLeft(chips.at(0)).dx);
  });
}
