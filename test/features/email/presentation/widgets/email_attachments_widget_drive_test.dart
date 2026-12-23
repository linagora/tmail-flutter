import 'dart:convert';

import 'package:core/core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/attachment_item_widget.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_attachments_widget.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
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
    Locale locale = const Locale('en'),
    VoidCallback? onTapDownloadAllButton,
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
          locale: locale,
          supportedLocales: [locale],
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
          ],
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
                  showDownloadAllAttachmentsButton: onTapDownloadAllButton != null,
                  onTapDownloadAllButton: onTapDownloadAllButton,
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

  Future<void> publishProgress(WidgetTester tester, {required int done, required int total}) async {
    ProviderScope.containerOf(tester.element(find.byType(EmailAttachmentsWidget)))
        .read(driveSaveProgressProvider(
          DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
        ).notifier)
        .publish({
      '${account.accountId.id.value}:email-1': SaveQueueProgress(done: done, total: total),
    });
    await tester.pump();
  }

  Future<void> pumpRunningQueue(WidgetTester tester) async {
    await _loadAppFont();
    await pump(
      tester,
      size: const Size(400, 800),
      email: shownEmail,
      attachments: [
        for (var i = 0; i < 3; i++)
          Attachment(name: 'file-$i.pdf', blobId: Id('blob-$i'), size: UnsignedInt(10)),
      ],
      onTapDownloadAllButton: () {},
    );
    await publishProgress(tester, done: 1, total: 3);
  }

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

  testWidgets('header shows its title whole beside Save all and Download all', (tester) async {
    await _loadAppFont();
    await pump(
      tester,
      size: const Size(1200, 800),
      email: shownEmail,
      attachments: [
        attachment,
        Attachment(name: 'notes.txt', blobId: Id('blob-2'), size: UnsignedInt(5)),
      ],
      onTapDownloadAllButton: () {},
    );

    expect(find.byTooltip('Save all to Drive'), findsOneWidget);
    expect(find.byKey(const ValueKey(UiKeys.downloadAllAttachmentsButton)), findsOneWidget);
    final title = tester.renderObject<RenderParagraph>(find.textContaining('2 Attachments'));
    expect(title.didExceedMaxLines, isFalse);
  });

  testWidgets('header offers no Download all when it is not enabled', (tester) async {
    await pump(tester, size: const Size(400, 800), email: shownEmail);

    expect(find.byKey(const ValueKey(UiKeys.downloadAllAttachmentsButton)), findsNothing);
  });

  testWidgets('narrow header keeps the Download all label whole at the default text size', (tester) async {
    await _loadAppFont();
    await pump(
      tester,
      size: const Size(360, 800),
      email: shownEmail,
      locale: const Locale('fr'),
      onTapDownloadAllButton: () {},
    );

    final label = tester.renderObject<RenderParagraph>(find.descendant(
      of: find.byKey(const ValueKey(UiKeys.downloadAllAttachmentsButton)),
      matching: find.byType(RichText),
    ));
    expect(label.didExceedMaxLines, isFalse);
  });

  testWidgets('progress shares the baseline of Download all', (tester) async {
    await pumpRunningQueue(tester);

    final downloadAll = find.descendant(
      of: find.byKey(const ValueKey(UiKeys.downloadAllAttachmentsButton)),
      matching: find.byType(RichText),
    );
    expect(
      _baselineOf(tester, find.text('1/3')),
      moreOrLessEquals(_baselineOf(tester, downloadAll), epsilon: 0.1),
    );
  });

  testWidgets('progress sits next to the stop icon', (tester) async {
    await pumpRunningQueue(tester);

    final stopIcon = find.descendant(of: find.byTooltip('Stop saving'), matching: find.byType(SvgPicture));
    expect(tester.getRect(find.text('1/3')).left - tester.getRect(stopIcon).right, 4);
  });

  testWidgets('narrow header fits Stop saving and Download all with large text', (tester) async {
    await _loadAppFont();
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const screenWidth = 360.0;
    const horizontalPadding = 16.0;
    await pump(
      tester,
      size: const Size(screenWidth, 800),
      email: shownEmail,
      attachments: [
        for (var i = 0; i < 12; i++)
          Attachment(name: 'file-$i.pdf', blobId: Id('blob-$i'), size: UnsignedInt(10)),
      ],
      locale: const Locale('fr'),
      onTapDownloadAllButton: () {},
    );
    await publishProgress(tester, done: 10, total: 12);

    expect(find.text('10/12'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const ValueKey(UiKeys.downloadAllAttachmentsButton))).right,
      lessThanOrEqualTo(screenWidth - horizontalPadding),
    );
  });
}

double _baselineOf(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText), matchRoot: true),
  );
  return paragraph.localToGlobal(Offset.zero).dy +
      paragraph.getDryBaseline(paragraph.constraints, TextBaseline.alphabetic)!;
}

/// The default test font is wider than the app font and would overflow too early.
Future<void> _loadAppFont() => (FontLoader('packages/linagora_design_flutter/TwakeInter')
      ..addFont(rootBundle.load(
        'packages/linagora_design_flutter/assets/fonts/TwakeInter-Regular.ttf',
      ))
      ..addFont(rootBundle.load(
        'packages/linagora_design_flutter/assets/fonts/TwakeInter-Medium.ttf',
      )))
    .load();
