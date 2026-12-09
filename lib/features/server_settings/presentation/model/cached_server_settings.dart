import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';

class CachedServerSettings with EquatableMixin {
  final AccountId accountId;
  final TMailServerSettingOptions options;
  final DateTime readAt;

  const CachedServerSettings({
    required this.accountId,
    required this.options,
    required this.readAt,
  });

  @override
  List<Object?> get props => [accountId, options, readAt];
}
