import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header_value.dart';
import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:model/email/email_action_type.dart';

/// The email a draft answers or forwards, kept in the draft as
/// `X-Twake-Answering: <keyword> <emailId>`, the format of the React client.
class EmailAnswering with EquatableMixin {
  static const String headerName = 'X-Twake-Answering';

  static final IndividualHeaderIdentifier header = IndividualHeaderIdentifier.asText(headerName);

  static const String answeredKeyword = r'$answered';

  static const String forwardedKeyword = r'$forwarded';

  static final RegExp _whitespaces = RegExp(r'\s+');

  /// Stands for an answered email that cannot be named, so reading it back fails closed.
  static final EmailAnswering unknown = EmailAnswering(answeredKeyword, EmailId(Id('unknown')));

  final String keyword;
  final EmailId emailId;

  const EmailAnswering(this.keyword, this.emailId);

  String get headerValue => '$keyword ${emailId.id.value}';

  /// Null for an action that answers no email.
  static EmailAnswering? ofAction(EmailActionType actionType, EmailId? emailId) {
    if (emailId == null) return null;
    return switch (actionType) {
      EmailActionType.reply ||
      EmailActionType.replyAll ||
      EmailActionType.replyToList =>
        EmailAnswering(answeredKeyword, emailId),
      EmailActionType.forward => EmailAnswering(forwardedKeyword, emailId),
      _ => null,
    };
  }

  /// Null without a known keyword, [unknown] when the keyword is not followed by one valid id.
  static EmailAnswering? parse(String? value) {
    final parts = (value ?? '').trim().split(_whitespaces);
    final keyword = parts.first;
    if (keyword != answeredKeyword && keyword != forwardedKeyword) return null;
    if (parts.length != 2) return unknown;
    try {
      return EmailAnswering(keyword, EmailId(Id(parts.last)));
    } on ArgumentError {
      return unknown;
    }
  }

  /// Reads the parsed header of a draft built here, else its raw headers.
  static EmailAnswering? fromEmail(Email? email) {
    final textValue = email?.individualHeaders[header];
    if (textValue is TextHeaderValue) return parse(textValue.value);
    return parse(_rawHeaderOf(email, headerName));
  }

  /// Whether [email] answers another one, by its `In-Reply-To`.
  static bool hasInReplyTo(Email? email) =>
      email?.inReplyTo?.ids.isNotEmpty == true ||
      _rawHeaderOf(email, 'In-Reply-To')?.trim().isNotEmpty == true;

  static String? _rawHeaderOf(Email? email, String name) => email?.headers
      ?.firstWhereOrNull((emailHeader) => emailHeader.name.toLowerCase() == name.toLowerCase())
      ?.value;

  @override
  List<Object?> get props => [keyword, emailId];
}
