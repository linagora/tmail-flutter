import 'package:core/presentation/resources/image_paths.dart';
import 'package:dio/dio.dart';
import 'package:tmail_ui_user/main/utils/localized_file_size_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/upload/domain/model/upload_task_id.dart';
import 'package:tmail_ui_user/features/upload/presentation/dialog/drive_oversize_upload_dialog_view.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/drive_oversize_transfer_state.dart';
import 'package:tmail_ui_user/features/upload/presentation/providers/drive_oversize_transfer_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../../../fixtures/widget_fixtures.dart';
import 'drive_oversize_upload_dialog_view_test.mocks.dart';

@GenerateNiceMocks([MockSpec<MailboxDashBoardController>()])
void main() {
  late MockMailboxDashBoardController dashboard;
  late ProviderContainer container;

  DriveOversizeTransferState makeItem(
    String id, {
    int fileSize = 1000,
    int sentBytes = 0,
    DriveOversizeTransferStatus status = DriveOversizeTransferStatus.waiting,
  }) =>
      DriveOversizeTransferState(
        taskId: UploadTaskId(id),
        fileName: '$id.txt',
        fileSize: fileSize,
        sentBytes: sentBytes,
        status: status,
        cancelToken: CancelToken(),
      );

  Future<void> pumpDialog(
    WidgetTester tester, {
    required List<DriveOversizeTransferState> items,
    bool isWebLayout = true,
  }) async {
    container.read(driveOversizeTransferProvider.notifier).start(items);
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: container,
      child: DriveOversizeUploadDialogView(
        imagePaths: ImagePaths(),
        isWebLayout: isWebLayout,
      ),
    ));
    // AppLocalizationsDelegate resolves asynchronously; the real subtree
    // only appears after that first async gap settles. pumpAndSettle can't
    // be used here — an indeterminate progress bar animates forever.
    await tester.pump();
    await tester.pump();
  }

  // Determinate bars animate to their value; an indeterminate one never settles.
  Future<double?> barValue(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    return tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator).first)
        .value;
  }

  setUp(() {
    Get.testMode = true;
    dashboard = MockMailboxDashBoardController();
    when(dashboard.onStart).thenReturn(InternalFinalCallback<void>(callback: () {}));
    when(dashboard.onDelete).thenReturn(InternalFinalCallback<void>(callback: () {}));
    when(dashboard.maxSizeAttachmentsPerEmail).thenReturn(null);
    Get.put<MailboxDashBoardController>(dashboard);
    container = ProviderContainer();
  });

  tearDown(() {
    Get.reset();
    container.dispose();
  });

  group('DriveOversizeUploadDialogView::', () {
    testWidgets('1 item renders 1 row', (tester) async {
      await pumpDialog(tester, items: [makeItem('a')]);
      expect(find.byType(LinagoraFileTransferRow), findsOneWidget);
    });

    testWidgets('3 items render 3 rows in one ListView', (tester) async {
      await pumpDialog(tester, items: [makeItem('a'), makeItem('b'), makeItem('c')]);
      expect(find.byType(LinagoraFileTransferRow), findsNWidgets(3));
      expect(find.byType(ListView), findsOneWidget);
    });

    testWidgets('a row with no bytes renders LinearProgressIndicator', (tester) async {
      await pumpDialog(tester, items: [makeItem('a', status: DriveOversizeTransferStatus.uploading)]);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(await barValue(tester), isNull);
    });

    testWidgets('a row with bytes renders a determinate bar at the right percent', (tester) async {
      await pumpDialog(tester, items: [
        makeItem('a', sentBytes: 400, status: DriveOversizeTransferStatus.uploading),
      ]);
      expect(await barValue(tester), closeTo(0.4, 0.001));
    });

    testWidgets('a linked row renders the bar at 1.0', (tester) async {
      await pumpDialog(tester, items: [
        makeItem('a', sentBytes: 1000, status: DriveOversizeTransferStatus.linked),
      ]);
      expect(await barValue(tester), equals(1.0));
    });

    testWidgets('a progress tick updates that row\'s bar', (tester) async {
      await pumpDialog(tester, items: [
        makeItem('a', sentBytes: 400, status: DriveOversizeTransferStatus.uploading),
        makeItem('b'),
      ]);

      container.read(driveOversizeTransferProvider.notifier)
        .reportProgress(const UploadTaskId('a'), 700, 1000);
      await tester.pump();

      expect(await barValue(tester), closeTo(0.7, 0.001));
    });

    testWidgets('a settled row renders no close icon button', (tester) async {
      await pumpDialog(tester, items: [makeItem('a', status: DriveOversizeTransferStatus.linked)]);
      expect(find.byKey(LinagoraFileTransferRow.cancelButtonKey), findsNothing);
    });

    Finder cancelButtonIgnorePointer() => find.ancestor(
          of: find.byKey(LinagoraFileTransferDialog.cancelAllButtonKey),
          matching: find.byType(IgnorePointer),
        ).first;

    testWidgets('Cancel button is non-interactive once every row is settled', (tester) async {
      await pumpDialog(tester, items: [makeItem('a', status: DriveOversizeTransferStatus.linked)]);
      final ignorePointer = tester.widget<IgnorePointer>(cancelButtonIgnorePointer());
      expect(ignorePointer.ignoring, isTrue);
    });

    testWidgets('Cancel button is interactive while a row is running', (tester) async {
      await pumpDialog(tester, items: [makeItem('a', status: DriveOversizeTransferStatus.uploading)]);
      final ignorePointer = tester.widget<IgnorePointer>(cancelButtonIgnorePointer());
      expect(ignorePointer.ignoring, isFalse);
    });

    testWidgets('tapping a row close button cancels only that row', (tester) async {
      await pumpDialog(tester, items: [makeItem('a'), makeItem('b')]);

      final rowCloseButton = find.descendant(
        of: find.byType(LinagoraFileTransferRow).first,
        matching: find.byKey(LinagoraFileTransferRow.cancelButtonKey),
      );
      await tester.tap(rowCloseButton);
      await tester.pump();

      final rows = container.read(driveOversizeTransferProvider);
      expect(rows[0].status, equals(DriveOversizeTransferStatus.cancelled));
      expect(rows[1].status, equals(DriveOversizeTransferStatus.waiting));
    });

    testWidgets('tapping the header close cancels every row', (tester) async {
      await pumpDialog(tester, items: [makeItem('a'), makeItem('b')]);

      final headerClose = find.byKey(LinagoraFileTransferDialog.closeButtonKey);
      await tester.tap(headerClose);
      await tester.pump();

      final rows = container.read(driveOversizeTransferProvider);
      expect(rows.every((row) => row.status == DriveOversizeTransferStatus.cancelled), isTrue);
    });

    testWidgets('isWebLayout true puts the bar inside the row', (tester) async {
      await pumpDialog(tester, items: [makeItem('a')], isWebLayout: true);
      final row = tester.widget<LinagoraFileTransferRow>(find.byType(LinagoraFileTransferRow));
      expect(row.layout, LinagoraFileTransferLayout.wide);
    });

    testWidgets('isWebLayout false puts the bar on its own line', (tester) async {
      await pumpDialog(tester, items: [makeItem('a')], isWebLayout: false);
      final row = tester.widget<LinagoraFileTransferRow>(find.byType(LinagoraFileTransferRow));
      expect(row.layout, LinagoraFileTransferLayout.compact);
    });

    testWidgets('each row leads with the icon of its file type', (tester) async {
      await pumpDialog(tester, items: [makeItem('a'), makeItem('b')]);

      final imagePaths = ImagePaths();
      final leadingAssets = tester
          .widgetList<LinagoraFileTransferRow>(find.byType(LinagoraFileTransferRow))
          .map((row) => ((row.leading as SvgPicture).bytesLoader as SvgAssetLoader).assetName);
      expect(leadingAssets, [imagePaths.icFileText, imagePaths.icFileText]);
    });

    AppLocalizations localizationsOf(WidgetTester tester) =>
        AppLocalizations.of(tester.element(find.byType(DriveOversizeUploadDialogView)));

    String statusLabelOf(WidgetTester tester) =>
        tester.widget<LinagoraFileTransferRow>(find.byType(LinagoraFileTransferRow)).statusLabel;

    final statusLabelCases = <({
      DriveOversizeTransferStatus status,
      String Function(AppLocalizations appLocalizations) expectedLabel,
    })>[
      (status: DriveOversizeTransferStatus.waiting, expectedLabel: (_) => LocalizedFileSizeFormatter.format(1000, fractionDigits: 0)),
      (status: DriveOversizeTransferStatus.uploading, expectedLabel: (_) => LocalizedFileSizeFormatter.format(1000, fractionDigits: 0)),
      (status: DriveOversizeTransferStatus.linked, expectedLabel: (l10n) => l10n.driveUploadRowDone),
      (status: DriveOversizeTransferStatus.failed, expectedLabel: (l10n) => l10n.driveUploadRowFailed),
      (status: DriveOversizeTransferStatus.cancelled, expectedLabel: (l10n) => l10n.driveUploadRowCancelled),
    ];
    for (final labelCase in statusLabelCases) {
      testWidgets('a row in ${labelCase.status.name} shows its status label', (tester) async {
        await pumpDialog(tester, items: [makeItem('a', status: labelCase.status)]);

        final expectedLabel = labelCase.expectedLabel(localizationsOf(tester));
        expect(statusLabelOf(tester), equals(expectedLabel));
        expect(find.text(expectedLabel), findsOneWidget);
      });
    }

    testWidgets('cancelling one of two running rows updates only that row to cancelled', (tester) async {
      await pumpDialog(tester, items: [
        makeItem('a', status: DriveOversizeTransferStatus.uploading),
        makeItem('b', status: DriveOversizeTransferStatus.uploading),
      ]);

      container.read(driveOversizeTransferProvider.notifier).cancel(const UploadTaskId('a'));
      await tester.pump();

      final rows = tester
          .widgetList<LinagoraFileTransferRow>(find.byType(LinagoraFileTransferRow))
          .toList();
      expect(
        rows.map((row) => row.statusLabel),
        equals([localizationsOf(tester).driveUploadRowCancelled, LocalizedFileSizeFormatter.format(1000, fractionDigits: 0)]),
      );
      expect(rows.map((row) => row.onCancel != null), equals([false, true]));
    });

    testWidgets('a linked row of unknown size renders the bar at 1.0', (tester) async {
      await pumpDialog(tester, items: [
        makeItem('a', fileSize: 0, status: DriveOversizeTransferStatus.linked),
      ]);

      expect(await barValue(tester), equals(1.0));
    });

    testWidgets('the description names the per-email size limit', (tester) async {
      when(dashboard.maxSizeAttachmentsPerEmail).thenReturn(UnsignedInt(26214400));
      await pumpDialog(tester, items: [makeItem('a')]);

      final appLocalizations = localizationsOf(tester);
      final expectedDescription =
          '${appLocalizations.driveOversizeDialogMessage(LocalizedFileSizeFormatter.format(26214400, fractionDigits: 0))}'
          '${appLocalizations.driveOversizeDialogMessageEmphasis}.';
      expect(find.text(expectedDescription, findRichText: true), findsOneWidget);
    });

    for (final status in [DriveOversizeTransferStatus.failed, DriveOversizeTransferStatus.cancelled]) {
      testWidgets('a row in ${status.name} with no bytes freezes an empty determinate bar', (tester) async {
        await pumpDialog(tester, items: [makeItem('a', status: status)]);

        expect(await barValue(tester), equals(0.0));
      });
    }

    testWidgets('tapping the Cancel button cancels every running row and leaves a linked row', (tester) async {
      await pumpDialog(tester, items: [
        makeItem('a', status: DriveOversizeTransferStatus.linked),
        makeItem('b', status: DriveOversizeTransferStatus.uploading),
        makeItem('c'),
      ]);

      await tester.tap(find.byKey(LinagoraFileTransferDialog.cancelAllButtonKey));
      await tester.pump();

      final statuses = container.read(driveOversizeTransferProvider).map((row) => row.status);
      expect(statuses, equals([
        DriveOversizeTransferStatus.linked,
        DriveOversizeTransferStatus.cancelled,
        DriveOversizeTransferStatus.cancelled,
      ]));
    });

    testWidgets('clearing the rows while the dialog is mounted keeps the last rows on screen', (tester) async {
      await pumpDialog(tester, items: [makeItem('a'), makeItem('b')]);

      container.read(driveOversizeTransferProvider.notifier).clear();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(LinagoraFileTransferRow), findsNWidgets(2));
    });
  });
}
