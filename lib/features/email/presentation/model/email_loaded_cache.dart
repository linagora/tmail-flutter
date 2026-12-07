import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/extensions/email_extension.dart';

/// Emails fetched with their body values, kept across email openings for one account at a time.
/// They hold the server HTML, not the transformed one, so inline images never sit here as base64.
/// That HTML is unsanitized: render it only through GetEmailContentInteractor.
class EmailLoadedCache {
  static const int limit = 20;

  final _entries = <EmailId, Email>{};
  final _receiptSentIds = <EmailId>{};
  AccountId? _accountId;

  Email? get(AccountId accountId, EmailId emailId) {
    if (accountId != _accountId) return null;
    final email = _entries.remove(emailId);
    // Reinserted so the emails opened most recently are the last to be evicted.
    if (email != null) _entries[emailId] = email;
    return email;
  }

  void put(AccountId accountId, EmailId emailId, Email email) {
    _keepOnly(accountId);
    // A load started before the receipt was sent still lacks $MDNSent and would ask for a second receipt.
    if (isStaleAfterReceipt(email)) return;
    while (!_entries.containsKey(emailId) && _entries.length >= limit) {
      _entries.remove(_entries.keys.first);
    }
    _entries[emailId] = email;
  }

  /// The server adds $MDNSent to the email, so the cached copy without it is dropped.
  void markReceiptSent(AccountId accountId, EmailId emailId) {
    // A receipt of an account no longer shown must not drop the cache of the shown one.
    if (_accountId != null && accountId != _accountId) return;
    _keepOnly(accountId);
    _entries.remove(emailId);
    _receiptSentIds.add(emailId);
  }

  bool isStaleAfterReceipt(Email email) =>
      _receiptSentIds.contains(email.id) && !email.hasMdnSent;

  void _keepOnly(AccountId accountId) {
    if (accountId == _accountId) return;
    clear();
    _accountId = accountId;
  }

  void clear() {
    _entries.clear();
    _receiptSentIds.clear();
    _accountId = null;
  }
}
