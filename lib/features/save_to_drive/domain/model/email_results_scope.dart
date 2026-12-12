import 'package:jmap_dart_client/jmap/account_id.dart';

/// Which email of which account a result belongs to, and the store generation
/// current when its work started.
class EmailResultsScope {
  final AccountId accountId;

  /// `<accountId>:<emailId>`.
  final String emailKey;
  final int generation;

  const EmailResultsScope({
    required this.accountId,
    required this.emailKey,
    required this.generation,
  });
}
