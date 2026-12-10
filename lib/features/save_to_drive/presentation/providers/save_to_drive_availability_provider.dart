import 'package:core/utils/platform_info.dart';
import 'package:equatable/equatable.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/providers/settings/local_settings_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_source.dart';
import 'package:workplace/data/model/workplace_enums.dart';

part 'save_to_drive_availability_provider.g.dart';

class SaveToDriveAvailability extends Equatable {
  const SaveToDriveAvailability({
    required this.account,
    required this.platformUrl,
    required this.unsupported,
  });

  static const empty = SaveToDriveAvailability(
    account: null,
    platformUrl: null,
    unsupported: {},
  );

  final ActiveAccount? account;
  final Uri? platformUrl;
  final Set<WorkplaceAction> unsupported;

  bool get gatesHold => account != null && platformUrl != null;
  bool get canSave => gatesHold && !unsupported.contains(WorkplaceAction.upload);
  bool get canLookup => gatesHold && !unsupported.contains(WorkplaceAction.lookup);
  bool get showsDriveUi => canSave || canLookup;

  @override
  List<Object?> get props => [account, platformUrl, unsupported];
}

Uri? _platformUrlOf(String? fqdn) {
  if (fqdn == null || fqdn.isEmpty) return null;
  return parseWorkplaceFqdnUri(fqdn);
}

SaveToDriveAvailability computeSaveToDriveAvailability({
  required ActiveAccount? account,
  required String? fqdn,
  required bool preferenceEnabled,
  required Set<WorkplaceAction> unsupported,
}) {
  if (PlatformInfo.isWeb) return SaveToDriveAvailability.empty;

  if (!preferenceEnabled) return SaveToDriveAvailability.empty;

  if (account == null) return SaveToDriveAvailability.empty;

  final platformUrl = _platformUrlOf(fqdn);
  if (platformUrl == null) return SaveToDriveAvailability.empty;
  if (!account.supportsCapability(
    SessionExtensions.linagoraUnauthenticatedBlobAccessCapability,
  )) {
    return SaveToDriveAvailability.empty;
  }

  return SaveToDriveAvailability(
    account: account,
    platformUrl: platformUrl,
    unsupported: unsupported,
  );
}

@Riverpod(keepAlive: true)
SaveToDriveAvailability saveToDriveAvailability(Ref ref) {
  return computeSaveToDriveAvailability(
    account: ref.watch(activeAccountProvider),
    fqdn: ref.watch(workplaceFqdnProvider),
    preferenceEnabled: ref.watch(localSettingsProvider).saveToDriveConfig.isEnabled,
    unsupported: ref.watch(saveToDriveSupportProvider),
  );
}
