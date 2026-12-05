import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';

/// Identifies the conversation view a save session is bound to.
class DriveSaveScopeKey with EquatableMixin {
  final AccountId accountId;
  final String anchorId;

  const DriveSaveScopeKey({required this.accountId, required this.anchorId});

  @override
  List<Object?> get props => [accountId, anchorId];
}
