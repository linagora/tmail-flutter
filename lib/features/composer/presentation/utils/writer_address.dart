import 'package:collection/collection.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';

/// Me as `Sender`: [address] named after my own identity with that address.
EmailAddress writerAddressFor(String address, Iterable<Identity> ownIdentities) {
  final name = ownIdentities
      .firstWhereOrNull((identity) => identity.email?.trim().toLowerCase() == address.toLowerCase())
      ?.name
      ?.trim();
  // A name that only repeats the address says nothing more.
  final isNameless = name == null || name.isEmpty || name.toLowerCase() == address.toLowerCase();
  return EmailAddress(isNameless ? null : name, address);
}
