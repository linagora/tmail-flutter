import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:core/core.dart';

extension MailAddressExtension on MailAddress {
  String? get getDisplayName {
    final readableDetails = getReadableLocalPartDetails();
    if(readableDetails == null) {
      return null;
    } else {
      return '${getLocalPartWithoutDetails()} [${readableDetails.sanitizedBidiForDisplay}]';
    }
  }

  EmailAddress asEmailAddress() {
    return EmailAddress(getDisplayName, asEncodedString());
  }
}