import 'package:json_annotation/json_annotation.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_config.dart';

part 'save_to_drive_config.g.dart';

@JsonSerializable()
class SaveToDriveConfig extends PreferencesConfig {
  static const keySuffix = 'SAVE_TO_DRIVE';

  final bool isEnabled;

  SaveToDriveConfig({this.isEnabled = false});

  @override
  String get configKey => keySuffix;

  factory SaveToDriveConfig.initial() => SaveToDriveConfig();

  factory SaveToDriveConfig.fromJson(Map<String, dynamic> json) =>
      _$SaveToDriveConfigFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$SaveToDriveConfigToJson(this);

  @override
  List<Object> get props => [isEnabled];
}
