import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_chip_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_chip_state_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

class SaveAllToDriveButton extends ConsumerWidget {
  const SaveAllToDriveButton({
    super.key,
    required this.email,
    required this.attachments,
    required this.imagePaths,
  });

  final PresentationEmail email;
  final List<Attachment> attachments;
  final ImagePaths imagePaths;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scopeKey = DriveSaveScope.maybeOf(context);
    final emailId = email.id;
    if (scopeKey == null || emailId == null) return const SizedBox.shrink();

    final availability = ref.watch(saveToDriveAvailabilityProvider);
    final account = availability.account;
    if (!availability.showsDriveUi || account == null) return const SizedBox.shrink();

    // Same rule as the chips: a file whose Drive reference is too long is not offered.
    final eligible = attachments
        .where((attachment) => SaveToDriveAttachmentChip.canReference(attachment, account.accountId, emailId))
        .toList();
    if (eligible.length < 2) return const SizedBox.shrink();

    final emailKey = SaveToDriveTarget.emailKeyOf(account.accountId, emailId);
    final progress = ref.watch(driveSaveProgressProvider(scopeKey).select(
      (queues) => queues[emailKey],
    ));
    // Chips offer no Save when UPLOAD is unsupported; only a running queue may still be stopped.
    if (progress == null && !availability.canSave) return const SizedBox.shrink();
    if (progress == null &&
        eligible.every((attachment) => ref.watch(saveToDriveChipStateProvider(
          scopeKey,
          DriveChipKey(
            emailKey: emailKey,
            blobId: attachment.blobId!.value,
            hasKeyword: email.keywords?[savedToDriveKeyword] == true,
          ),
        )) == LinagoraAttachmentDriveState.saved)) {
      return const SizedBox.shrink();
    }

    final l = AppLocalizations.of(context);
    final session = ref.read(driveSaveSessionProvider(scopeKey).notifier);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: LinagoraSaveAllDriveButton(
        saveIcon: SvgPicture.asset(imagePaths.icCloudPlus, width: 24, height: 24),
        label: l.saveAllToDrive,
        // The button centers the icon in its tap area, which leaves a wide gap before the progress.
        stopIcon: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SvgPicture.asset(imagePaths.icStopSaving, width: 24, height: 24),
        ),
        // Same text style as Download all, so both share one baseline.
        style: LinagoraAttachmentChipStyle.of(context).copyWith(
          textStyle: ThemeUtils.textStyleBodyBody1().copyWith(color: AppColor.steelGray400),
        ),
        stopLabel: l.stopSaving,
        progress: progress == null ? null : '${progress.done}/${progress.total}',
        onStop: () => session.stop(emailKey),
        onSave: () {
          session.save([
            for (final attachment in eligible)
              SaveToDriveTarget(
                session: account.session,
                accountId: account.accountId,
                emailId: emailId,
                attachment: attachment,
                keywords: email.keywords,
              ),
          ]);
        },
      ),
    );
  }
}
