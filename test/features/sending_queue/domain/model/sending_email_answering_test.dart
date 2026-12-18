import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/email_action_type.dart';
import 'package:tmail_ui_user/features/composer/domain/extensions/email_request_extension.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_request.dart';
import 'package:tmail_ui_user/features/offline_mode/extensions/sending_email_hive_cache_extension.dart';
import 'package:tmail_ui_user/features/offline_mode/model/sending_state.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/extensions/sending_email_extension.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/model/sending_email.dart';

void main() {
  final answering = EmailAnswering(EmailAnswering.forwardedKeyword, EmailId(Id('original-1')));
  final request = EmailRequest(email: Email(), emailActionType: EmailActionType.editDraft, answering: answering);
  final sendingEmail = request.toSendingEmail('sending-1');

  test('should queue what an email answers', () {
    expect(sendingEmail.answering, answering);
    expect(request.withUpdatedEmailHeaderMdn('mdn@example.com').answering, answering);
  });

  test('should keep what a queued email answers through the stored entry', () {
    expect(sendingEmail.toHiveCache().toSendingEmail().answering, answering);
    expect(SendingEmail.fromJson(sendingEmail.toJson()).answering, answering);
  });

  test('should keep what a queued email answers through every copy', () {
    for (final copy in [
      sendingEmail.toggleSelection(),
      sendingEmail.unSelected(),
      sendingEmail.updatingSendingState(SendingState.error),
    ]) {
      expect(copy.answering, answering);
    }
    expect(sendingEmail.toEmailRequest().answering, answering);
  });

  test('should read a stored entry without what it answers as answering nothing', () {
    final legacy = EmailRequest(email: Email(), emailActionType: EmailActionType.compose).toSendingEmail('sending-2');

    expect(legacy.toHiveCache().toSendingEmail().answering, isNull);
    expect(SendingEmail.fromJson(legacy.toJson()).answering, isNull);
    expect(legacy.toJson().containsKey('answering'), isFalse);
  });

  test('should tell entries that answer different emails apart', () {
    SendingEmail entry(EmailAnswering? answering) => SendingEmail(
      sendingId: 'sending-1',
      email: Email(),
      emailActionType: EmailActionType.editDraft,
      createTime: DateTime(2026),
      answering: answering,
    );

    expect(entry(answering), entry(answering));
    expect(entry(answering), isNot(entry(null)));
    expect(entry(answering).toHiveCache(), entry(answering).toHiveCache());
    expect(entry(answering).toHiveCache(), isNot(entry(null).toHiveCache()));
  });

  test('should tell requests that answer different emails apart', () {
    EmailRequest requestOf(EmailAnswering? answering) =>
        EmailRequest(email: Email(), emailActionType: EmailActionType.editDraft, answering: answering);

    expect(requestOf(answering), requestOf(answering));
    expect(requestOf(answering), isNot(requestOf(null)));
  });
}
