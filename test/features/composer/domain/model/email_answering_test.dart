import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header_value.dart';
import 'package:model/email/email_action_type.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';

void main() {
  for (final value in [r'$answered abc@def', r'$answered <abc>', r'$forwarded a.b', r'$answered', r'$answered a b']) {
    test('parse should give the unknown email WHEN the id is not valid: $value', () {
      expect(EmailAnswering.parse(value), EmailAnswering.unknown);
    });
  }

  final emailId = EmailId(Id('original-1'));
  final answering = EmailAnswering(EmailAnswering.answeredKeyword, emailId);

  group('headerValue', () {
    test('should write the keyword then the email id', () {
      expect(answering.headerValue, r'$answered original-1');
    });
  });

  group('ofAction', () {
    for (final actionType in [EmailActionType.reply, EmailActionType.replyAll, EmailActionType.replyToList]) {
      test('should answer the email WHEN the action is $actionType', () {
        expect(EmailAnswering.ofAction(actionType, emailId), answering);
      });
    }

    test('should forward the email WHEN the action is forward', () {
      expect(
        EmailAnswering.ofAction(EmailActionType.forward, emailId),
        EmailAnswering(EmailAnswering.forwardedKeyword, emailId),
      );
    });

    test('should be null WHEN the action answers no email', () {
      expect(EmailAnswering.ofAction(EmailActionType.compose, emailId), isNull);
      expect(EmailAnswering.ofAction(EmailActionType.editDraft, emailId), isNull);
    });

    test('should be null WHEN the email has no id', () {
      expect(EmailAnswering.ofAction(EmailActionType.reply, null), isNull);
    });
  });

  group('parse', () {
    test('should read a header written by headerValue', () {
      expect(EmailAnswering.parse(answering.headerValue), answering);
    });

    test('should accept surrounding and repeated whitespace', () {
      expect(EmailAnswering.parse(' \$forwarded \t original-1 '), EmailAnswering(EmailAnswering.forwardedKeyword, emailId));
    });

    test('should be null WHEN the value is missing or blank', () {
      expect(EmailAnswering.parse(null), isNull);
      expect(EmailAnswering.parse(''), isNull);
      expect(EmailAnswering.parse('   '), isNull);
    });

    test('should be null WHEN the keyword is unknown', () {
      expect(EmailAnswering.parse(r'$seen original-1'), isNull);
    });
  });

  group('fromEmail', () {
    test('should read the parsed individual header', () {
      final email = Email(individualHeaders: {EmailAnswering.header: TextHeaderValue(answering.headerValue)});

      expect(EmailAnswering.fromEmail(email), answering);
    });

    test('should read the raw header whatever its case', () {
      final email = Email(headers: {EmailHeader('x-twake-answering', answering.headerValue)});

      expect(EmailAnswering.fromEmail(email), answering);
    });

    test('should be null WHEN the email has no such header', () {
      expect(EmailAnswering.fromEmail(Email(headers: {EmailHeader('Subject', 'x')})), isNull);
      expect(EmailAnswering.fromEmail(null), isNull);
    });
  });

  group('hasInReplyTo', () {
    test('should be true WHEN the parsed In-Reply-To has an id', () {
      expect(EmailAnswering.hasInReplyTo(Email(inReplyTo: MessageIdsHeaderValue({'a@example.com'}))), isTrue);
    });

    test('should be true WHEN the raw In-Reply-To has a value', () {
      expect(EmailAnswering.hasInReplyTo(Email(headers: {EmailHeader('in-reply-to', '<a@example.com>')})), isTrue);
    });

    test('should be false WHEN In-Reply-To is missing or empty', () {
      expect(EmailAnswering.hasInReplyTo(Email(inReplyTo: MessageIdsHeaderValue({}))), isFalse);
      expect(EmailAnswering.hasInReplyTo(Email(headers: {EmailHeader('In-Reply-To', '  ')})), isFalse);
      expect(EmailAnswering.hasInReplyTo(null), isFalse);
    });
  });
}
