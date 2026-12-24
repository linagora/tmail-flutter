import 'package:core/utils/mail/mail_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/mail_address_extension.dart';

enum MailtoLinkSource {
  /// A link that may hold a folder sub-address, such as one clicked in an email.
  recipient,

  /// A `List-Unsubscribe` or `List-Post` link: its address belongs to the list and may hold a token.
  listHeader,
}

/// Reads the addresses of a `mailto:` link without losing the percent-encoding of folder sub-addresses.
abstract class MailtoAddressParser {
  static const String addressSeparator = ',';

  /// Details that are valid as they are, like the token of `leave+t=abc@list.com`. A `%` needs encoding,
  /// unless a second `+` shows that this is no folder address: Twake Mail writes `+` as `%2B` in a folder name.
  static final RegExp _plainDetails = RegExp(
    r"^(?:[\w.!#$&'*/=?^`{|}~-]+|[\w.!#$&'*/=?^`{|}~%-]*\+[\w.!#$&'*/=?^`{|}~%+-]*)$");

  static final RegExp _singlePlusAddress = RegExp(r'^([^+@]+)\+([^+@]+)@([^@]+)$');
  static final RegExp _separators = RegExp('[,+@]');

  static Iterable<String> addressesFromPath(String encodedPath, MailtoLinkSource source) {
    return switch (source) {
      MailtoLinkSource.recipient => encodedPath.split(addressSeparator).expand(_decodeAddresses),
      MailtoLinkSource.listHeader => Uri.decodeComponent(encodedPath).split(addressSeparator),
    };
  }

  /// `%2C`, `%40` and `%2B` belong to a folder name only in the details of one sub-address,
  /// else the link encodes the address or the whole list.
  static List<String> _decodeAddresses(String encoded) {
    final subaddress = _singlePlusAddress.firstMatch(encoded);
    if (subaddress != null) {
      final user = _decode(subaddress[1]!);
      final domain = _decode(subaddress[3]!);
      // The `+` of a quoted local part (`"bob+tag"@example.com`) starts no details.
      if (!user.startsWith('"') && !_separators.hasMatch('$user$domain')) {
        return ['$user+${_readDetails(subaddress[2]!)}@$domain'];
      }
    }
    return _decode(encoded).split(addressSeparator);
  }

  /// Keeps the text when its escapes are not valid UTF-8, like the `%E9` of a Latin-1 link.
  static String _decode(String encoded) {
    try {
      return Uri.decodeComponent(encoded);
    } catch (_) {
      return encoded;
    }
  }

  static String _readDetails(String encoded) {
    final details = _decode(encoded);
    final isReadyToSend = _isFolderEncoding(details) || (_plainDetails.hasMatch(details) && !details.contains('+'));
    return isReadyToSend ? details : MailAddress.customUriEncode(details);
  }

  /// True for `My%20Folder`, which a link that encodes its `%` (RFC 6068) holds as `My%2520Folder`.
  /// False for `Q%41`: Twake Mail never encodes a letter, so this is the folder name itself.
  static bool _isFolderEncoding(String details) {
    if (!details.contains('%')) return false;
    try {
      return MailAddress.customUriEncode(Uri.decodeComponent(details)).toLowerCase() == details.toLowerCase();
    } catch (_) {
      // A `%` that starts no escape is part of the name.
      return false;
    }
  }

  /// Percent-encodes the folder names of a sub-address that lost its encoding.
  /// Any other address is kept as written: its receiver may not decode the details.
  static EmailAddress toEmailAddress(String address, {MailtoLinkSource source = MailtoLinkSource.recipient}) {
    if (source == MailtoLinkSource.listHeader) return EmailAddress(null, address);
    try {
      final mailAddress = MailAddress.validateAddress(address);
      final details = mailAddress.getLocalPartDetails();
      if (details != null && !_plainDetails.hasMatch(details)) {
        return mailAddress.asEmailAddress();
      }
    } catch (_) {
      // Not an address the composer can encode, so it shows the text of the link.
    }
    return EmailAddress(null, address);
  }
}
