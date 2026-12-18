import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/create_email_request.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/session_fixtures.dart';

void main() {
  group('CreateEmailRequest props:', () {
    CreateEmailRequest build({bool isRequired = false, EmailAnswering? answering}) =>
        CreateEmailRequest(
          session: SessionFixtures.aliceSession,
          accountId: AccountFixtures.aliceAccountId,
          emailActionType: EmailActionType.reply,
          ownEmailAddress: 'alice@example.com',
          subject: 'Re: subject',
          emailContent: '<p>reply</p>',
          isRestrictedDistributionRequired: isRequired,
          answering: answering,
        );

    test('should differ WHEN only the required restriction differs', () {
      expect(build(isRequired: true), isNot(build()));
      expect(build(isRequired: true), build(isRequired: true));
    });

    test('should differ WHEN only the answered email differs', () {
      final answering = EmailAnswering(EmailAnswering.answeredKeyword, EmailId(Id('original-1')));

      expect(build(answering: answering), isNot(build()));
      expect(build(answering: answering), build(answering: answering));
    });
  });
}
