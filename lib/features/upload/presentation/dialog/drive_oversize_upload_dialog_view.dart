import 'package:core/presentation/resources/image_paths.dart';
import 'package:tmail_ui_user/main/utils/localized_file_size_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/drive_oversize_transfer_state.dart';
import 'package:tmail_ui_user/features/upload/presentation/providers/drive_oversize_transfer_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Binds the oversize transfer state to the design-system file transfer
/// dialog. The surface itself is the presenter's job.
class DriveOversizeUploadDialogView extends ConsumerStatefulWidget {
  final ImagePaths imagePaths;
  final bool isWebLayout;

  const DriveOversizeUploadDialogView({
    super.key,
    required this.imagePaths,
    required this.isWebLayout,
  });

  @override
  ConsumerState<DriveOversizeUploadDialogView> createState() =>
      _DriveOversizeUploadDialogViewState();
}

class _DriveOversizeUploadDialogViewState
    extends ConsumerState<DriveOversizeUploadDialogView> {
  /// Rows held on screen after clear(), while the closing dialog animates out.
  List<DriveOversizeTransferState> _closingRows = const [];

  LinagoraFileTransferLayout get _layout => widget.isWebLayout
      ? LinagoraFileTransferLayout.wide
      : LinagoraFileTransferLayout.compact;

  /// The close asset has no inner padding, so the icon size is the 14px Figma glyph.
  LinagoraFileTransferStyle get _style =>
      LinagoraFileTransferStyle.forLayout(_layout)
          .copyWith(rowCloseIconSize: 14, headerCloseIconSize: 14);

  @override
  Widget build(BuildContext context) {
    ref.listen<List<DriveOversizeTransferState>>(driveOversizeTransferProvider,
        (previous, next) {
      if (next.isEmpty && previous != null && previous.isNotEmpty) {
        setState(() => _closingRows = previous);
      } else if (next.isNotEmpty && _closingRows.isNotEmpty) {
        setState(() => _closingRows = const []);
      }
    });
    final liveCount = ref.watch(
      driveOversizeTransferProvider.select((items) => items.length));
    final itemCount = liveCount == 0 ? _closingRows.length : liveCount;
    final anyRunning = ref.watch(driveOversizeTransferProvider.select(
      (items) => items.any((item) => !item.status.settled)));
    final notifier = ref.read(driveOversizeTransferProvider.notifier);
    final appLocalizations = AppLocalizations.of(context);

    // Header ✕ means the same as Cancel: abandon the batch and close.
    return LinagoraFileTransferDialog(
      layout: _layout,
      style: _style,
      title: appLocalizations.attachingFileTitle,
      description: _buildDescription(appLocalizations),
      itemCount: itemCount,
      itemBuilder: (_, index) => _DriveOversizeUploadRowSlot(
        index: index,
        imagePaths: widget.imagePaths,
        layout: _layout,
        style: _style,
        fallback: index < _closingRows.length ? _closingRows[index] : null,
      ),
      cancelLabel: appLocalizations.cancel,
      onClose: notifier.cancelAll,
      closeTooltip: appLocalizations.cancel,
      onCancelAll: notifier.cancelAll,
      showCancelAll: anyRunning,
    );
  }

  /// "Your file is larger than 25 MB. It will be uploaded to Twake Drive and
  /// attached as **a link**." — the trailing run is emphasised, as in Figma.
  InlineSpan _buildDescription(AppLocalizations appLocalizations) {
    final maxSize = LocalizedFileSizeFormatter.format(
      Get.find<MailboxDashBoardController>().maxSizeAttachmentsPerEmail?.value ?? 0,
      fractionDigits: 0,
    );
    return TextSpan(
      children: [
        TextSpan(text: appLocalizations.driveOversizeDialogMessage(maxSize)),
        TextSpan(
          text: appLocalizations.driveOversizeDialogMessageEmphasis,
          style: _style.emphasisTextStyle,
        ),
        const TextSpan(text: '.'),
      ],
    );
  }
}

/// Watches only its own row, so a progress tick leaves the rest of the dialog alone.
class _DriveOversizeUploadRowSlot extends ConsumerWidget {
  final int index;
  final ImagePaths imagePaths;
  final LinagoraFileTransferLayout layout;
  final LinagoraFileTransferStyle style;
  final DriveOversizeTransferState? fallback;

  const _DriveOversizeUploadRowSlot({
    required this.index,
    required this.imagePaths,
    required this.layout,
    required this.style,
    required this.fallback,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(driveOversizeTransferProvider.select(
      (items) => index < items.length ? items[index] : null)) ?? fallback;
    // Empty after clear(); the closing dialog shows the last rows.
    if (item == null) return const SizedBox.shrink();
    final notifier = ref.read(driveOversizeTransferProvider.notifier);
    final appLocalizations = AppLocalizations.of(context);
    return LinagoraFileTransferRow(
      layout: layout,
      style: style,
      fileName: item.fileName,
      statusLabel: _statusLabel(item, appLocalizations),
      cancelTooltip: appLocalizations.cancel,
      progress: _progress(item),
      // A settled row has nothing left to cancel.
      onCancel: item.status.settled ? null : () => notifier.cancel(item.taskId),
      leading: SvgPicture.asset(item.getIcon(imagePaths), width: 20, height: 20),
    );
  }

  /// `332M` while running (the design shows size, not percent); a terminal
  /// word once the row settles.
  String _statusLabel(
    DriveOversizeTransferState item,
    AppLocalizations appLocalizations,
  ) =>
      switch (item.status) {
        DriveOversizeTransferStatus.waiting ||
        DriveOversizeTransferStatus.uploading => LocalizedFileSizeFormatter.format(item.fileSize, fractionDigits: 0),
        DriveOversizeTransferStatus.linked => appLocalizations.driveUploadRowDone,
        DriveOversizeTransferStatus.failed => appLocalizations.driveUploadRowFailed,
        DriveOversizeTransferStatus.cancelled =>
          appLocalizations.driveUploadRowCancelled,
      };

  /// The bridge path reports no bytes, so it stays indeterminate (null) rather
  /// than sitting at 0%; a settled row freezes its bar.
  double? _progress(DriveOversizeTransferState item) {
    if (item.status == DriveOversizeTransferStatus.linked) return 1.0;
    if (!item.status.settled && item.sentBytes == 0) return null;
    return item.progress;
  }
}
