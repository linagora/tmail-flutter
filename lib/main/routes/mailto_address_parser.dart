import 'package:core/utils/mail/mail_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/mail_address_extension.dart';

enum MailtoLinkSource {
  /// A link that may hold a folder sub-address, such as one clicked in an email.
  recipient,

  /// A `List-Unsubscribe` link: its address is never a folder sub-address and may hold a token.
  unsubscribe,
}

/// Reads the addresses of a `mailto:` link without losing the percent-encoding of folder sub-addresses.
abstract class MailtoAddressParser {
  static const String addressSeparator = ',';

  /// Local part details that are valid in an address as they are, like the token of `leave+t=abc@list.com`.
  static final RegExp _plainDetails = RegExp(r"^[a-zA-Z0-9.!#$&'*+/=?^_`{|}~-]+$");

  static Iterable<String> addressesFromPath(String encodedPath, MailtoLinkSource source) {
    return switch (source) {
      MailtoLinkSource.recipient => encodedPath.split(addressSeparator).expand(_decodeAddresses),
      MailtoLinkSource.unsubscribe => Uri.decodeComponent(encodedPath).split(addressSeparator),
    };
  }

  /// `%2C`, `%40` and `%2B` belong to a folder name when [encoded] is one sub-address,
  /// else they are the separators of a fully encoded list.
  static List<String> _decodeAddresses(String encoded) {
    final decoded = Uri.decodeComponent(encoded);
    if (decoded == encoded) return [encoded];
    for (final candidate in [decoded, encoded]) {
      try {
        final mailAddress = MailAddress.validateAddress(candidate);
        final hasPlusInDetails = mailAddress.getLocalPartDetails()?.contains('+') == true;
        return [hasPlusInDetails ? mailAddress.asEncodedString() : candidate];
      } catch (_) {
        // Not a single address in this form.
      }
    }
    return decoded.split(addressSeparator);
  }

  /// Percent-encodes the folder names of a sub-address again, since the link was decoded.
  /// Any other address is kept as written: its receiver may not decode the details.
  static EmailAddress toEmailAddress(String address) {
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
