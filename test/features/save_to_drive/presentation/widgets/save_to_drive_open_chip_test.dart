import 'dart:convert';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:workplace/data/model/workplace_enums.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _SvgBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(
        Uint8List.fromList(utf8.encode(
          '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>',
        )),
      );
}

Future<ProviderContainer> _pumpChip(
  WidgetTester tester, {
  Set<WorkplaceAction> unsupported = const {},
  bool hasFile = true,
}) async {
  final accountId = DelegationFixtures.aliceAccountId;
  final emailId = EmailId(Id('email-1'));
  const blobId = 'blob-1';
  final platformUrl = Uri.parse('https://user.example.com');
  final container = ProviderContainer.test(
    overrides: [
      saveToDriveAvailabilityProvider.overrideWith((ref) => SaveToDriveAvailability(
            account: ref.watch(activeAccountProvider),
            platformUrl: platformUrl,
            unsupported: unsupported,
          )),
    ],
  );
  container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: DefaultAssetBundle(
      bundle: _SvgBundle(),
      child: MaterialApp(
        localizationsDelegates: const [AppLocalizationsDelegate()],
        home: Scaffold(
          body: DriveSaveScope(
            scopeKey: DriveSaveScopeKey(accountId: accountId, anchorId: 'a'),
            child: SaveToDriveAttachmentChip(
              attachment: Attachment(name: 'report.pdf', blobId: Id(blobId), size: UnsignedInt(10)),
              email: PresentationEmail(id: emailId),
              imagePaths: ImagePaths(),
            ),
          ),
        ),
      ),
    ),
  ));

  if (hasFile) {
    final results = container.read(saveToDriveResultsProvider.notifier);
    results.writeSaveOutcome(
      EmailResultsScope(
        accountId: accountId,
        emailKey: SaveToDriveTarget.emailKeyOf(accountId, emailId),
        generation: results.generation,
      ),
      blobId,
      BlobFoundResult('file-1', DateTime.utc(2026)),
    );
  }
  await tester.pumpAndSettle();
  return container;
}

// Disposed inside the test so the results store's eviction timer does not outlive it.
Future<void> _release(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
}

void main() {
  testWidgets('shows See in Drive when LOOKUP is supported and the file ID is known', (tester) async {
    final container = await _pumpChip(tester, unsupported: {WorkplaceAction.upload});

    expect(find.bySemanticsLabel('See in Drive'), findsOneWidget);
    await _release(tester, container);
  });

  testWidgets('keeps the saved indicator when LOOKUP is unsupported', (tester) async {
    final container = await _pumpChip(tester, unsupported: {WorkplaceAction.lookup});

    expect(find.bySemanticsLabel('See in Drive'), findsNothing);
    expect(find.bySemanticsLabel('Saved to Twake Drive'), findsOneWidget);
    await _release(tester, container);
  });

  testWidgets('hides See in Drive when no file ID is known', (tester) async {
    final container = await _pumpChip(tester, hasFile: false);

    expect(find.bySemanticsLabel('See in Drive'), findsNothing);
    await _release(tester, container);
  });
}
