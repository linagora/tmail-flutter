import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';

/// Emails fetched with their body values, kept across email openings for one account at a time.
/// They hold the server HTML, not the transformed one, so inline images never sit here as base64.
/// That HTML is unsanitized: render it only through GetEmailContentInteractor.
class EmailLoadedCache {
  static const int limit = 20;

  final _entries = <EmailId, Email>{};
  AccountId? _accountId;

  Email? get(AccountId accountId, EmailId emailId) {
    if (accountId != _accountId) return null;
    final email = _entries.remove(emailId);
    // Reinserted so the emails opened most recently are the last to be evicted.
    if (email != null) _entries[emailId] = email;
    return email;
  }

  void put(AccountId accountId, EmailId emailId, Email email) {
    if (accountId != _accountId) {
      _entries.clear();
      _accountId = accountId;
    }
    while (!_entries.containsKey(emailId) && _entries.length >= limit) {
      _entries.remove(_entries.keys.first);
    }
    _entries[emailId] = email;
  }

  void remove(EmailId emailId) => _entries.remove(emailId);

  void clear() {
    _entries.clear();
    _accountId = null;
  }
}
