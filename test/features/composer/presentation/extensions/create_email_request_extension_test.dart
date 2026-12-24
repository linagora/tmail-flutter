import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_body_part.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header_value.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/create_email_request_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/create_email_request.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/screen_display_mode.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_persistent_cache.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/session_fixtures.dart';

void main() {
  final createEmailRequest = CreateEmailRequest(
    session: SessionFixtures.aliceSession,
    accountId: AccountFixtures.aliceAccountId,
    emailActionType: EmailActionType.editDraft,
    ownEmailAddress: SessionFixtures
      .aliceSession
      .getOwnEmailAddressOrEmpty(),
    subject: 'subject',
    emailContent: 'emailContent',
  );

  group('create email request extension test:', () {
    for (final actionType in [
      EmailActionType.reopenComposerBrowser,
      EmailActionType.restoreComposerFromPersistentCache,
    ]) {
      test('restored reply keeps threading headers when generating the email for $actionType', () {
        final messageId = MessageIdsHeaderValue({'original@example.com'});
        final request = CreateEmailRequest(
          session: SessionFixtures.aliceSession,
          accountId: AccountFixtures.aliceAccountId,
          emailActionType: actionType,
          ownEmailAddress: 'alice@example.com',
          subject: 'Re: subject',
          emailContent: '<p>reply</p>',
          messageId: messageId,
          references: MessageIdsHeaderValue({'ancestor@example.com'}),
        );

        final email = request.generateEmail(
          newEmailContent: request.emailContent,
          newEmailAttachments: {},
          userAgent: '',
          partId: PartId('reply-body'),
        );

        expect(email.inReplyTo, messageId);
        expect(email.references?.ids,
            containsAll(['original@example.com', 'ancestor@example.com']));
      });
    }

    test(
      'should return email with identity header '
      'when generateEmail is called '
      'and withIdentityHeader is true',
    () {
      // act
      final result = createEmailRequest.generateEmail(
        newEmailContent: 'newEmailContent',
        newEmailAttachments: {},
        userAgent: 'userAgent',
        partId: PartId('value'),
        withIdentityHeader: true
      );
      
      // assert
      expect(result.identityHeader, isNotNull);
    });

    test(
      'should return email without identity header '
      'when generateEmail is called '
      'and withIdentityHeader is false',
    () {
      // act
      final result = createEmailRequest.generateEmail(
        newEmailContent: 'newEmailContent',
        newEmailAttachments: {},
        userAgent: 'userAgent',
        partId: PartId('value'),
        withIdentityHeader: false
      );
      
      // assert
      expect(result.identityHeader, isNull);
    });

    test(
      'should return email with mdn and return path headers '
      'when generateEmail is called '
      'and hasRequestReadReceipt is true',
    () {
      // arrange
      final createEmailRequest = CreateEmailRequest(
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
        emailActionType: EmailActionType.editDraft,
        ownEmailAddress: SessionFixtures
          .aliceSession
          .getOwnEmailAddressOrEmpty(),
        subject: 'subject',
        emailContent: 'emailContent',
        hasRequestReadReceipt: true,
      );
      
      // act
      final result = createEmailRequest.generateEmail(
        newEmailContent: 'newEmailContent',
        newEmailAttachments: {},
        userAgent: 'userAgent',
        partId: PartId('value'),
        withIdentityHeader: false
      );
      
      // assert
      expect(
        result.headerMdn?.value,
        createEmailRequest.createMdnEmailAddress(),
      );
      expect(
        result.headerReturnPath?.value,
        createEmailRequest.createMdnEmailAddress(),
      );
    });
  });

  group('generateEmail sender:', () {
    final writer = EmailAddress('Alice', 'alice@example.com');

    CreateEmailRequest requestWithSender(Set<EmailAddress>? sender) => CreateEmailRequest(
      session: SessionFixtures.aliceSession,
      accountId: AccountFixtures.aliceAccountId,
      emailActionType: EmailActionType.compose,
      ownEmailAddress: 'alice@example.com',
      subject: 'subject',
      emailContent: 'emailContent',
      sender: sender,
    );

    Email generate(CreateEmailRequest request, {bool isTemplate = false}) => request.generateEmail(
      newEmailContent: request.emailContent,
      newEmailAttachments: {},
      userAgent: 'userAgent',
      partId: PartId('value'),
      isTemplate: isTemplate,
    );

    test('should carry the sender of the request on a sent email', () {
      expect(generate(requestWithSender({writer})).sender, {writer});
    });

    test('should carry the sender of the request on a draft', () {
      final email = requestWithSender({writer}).generateEmail(
        newEmailContent: 'content',
        newEmailAttachments: {},
        userAgent: 'userAgent',
        partId: PartId('value'),
        isDraft: true,
      );

      expect(email.sender, {writer});
    });

    test('should not carry a sender on a template', () {
      expect(generate(requestWithSender({writer}), isTemplate: true).sender, isNull);
    });

    test('should not carry a sender when the request has none', () {
      expect(generate(requestWithSender(null)).sender, isNull);
    });
  });

  group('CreateEmailRequestExtension.createKeywords', () {
    late Session session;
    late AccountId accountId;

    setUp(() {
      session = SessionFixtures.aliceSession;
      accountId = AccountFixtures.aliceAccountId;
    });

    CreateEmailRequest buildRequest({
      MailboxId? draftsMailboxId,
      MailboxId? templateMailboxId,
      List<KeyWordIdentifier>? keywords,
    }) {
      return CreateEmailRequest(
        session: session,
        accountId: accountId,
        emailActionType: EmailActionType.compose,
        ownEmailAddress: 'user@example.com',
        subject: 'subject',
        emailContent: 'content',
        draftsMailboxId: draftsMailboxId,
        templateMailboxId: templateMailboxId,
        keywords: keywords,
      );
    }

    test('returns null when drafts, template and keywords are all null', () {
      final request = buildRequest();

      final result = request.createKeywords();

      expect(result, isNull);
    });

    test('returns \$draft and \$seen when draftsMailboxId is provided', () {
      final request = buildRequest(
        draftsMailboxId: MailboxId(Id('drafts')),
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailDraft: true,
        KeyWordIdentifier.emailSeen: true,
      });
    });

    test('returns only \$seen when templateMailboxId is provided', () {
      final request = buildRequest(
        templateMailboxId: MailboxId(Id('template')),
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailSeen: true,
      });
    });

    test('returns only custom keywords when keywords is provided alone', () {
      final request = buildRequest(
        keywords: [
          KeyWordIdentifier.emailFlagged,
          KeyWordIdentifier.emailAnswered,
        ],
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailFlagged: true,
        KeyWordIdentifier.emailAnswered: true,
      });
    });

    test('merges drafts keywords with custom keywords', () {
      final request = buildRequest(
        draftsMailboxId: MailboxId(Id('drafts')),
        keywords: [
          KeyWordIdentifier.emailFlagged,
        ],
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailDraft: true,
        KeyWordIdentifier.emailSeen: true,
        KeyWordIdentifier.emailFlagged: true,
      });
    });

    test('merges template keywords with custom keywords', () {
      final request = buildRequest(
        templateMailboxId: MailboxId(Id('template')),
        keywords: [
          KeyWordIdentifier.emailFlagged,
        ],
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailSeen: true,
        KeyWordIdentifier.emailFlagged: true,
      });
    });

    test('does not duplicate \$seen if provided in custom keywords', () {
      final request = buildRequest(
        templateMailboxId: MailboxId(Id('template')),
        keywords: [
          KeyWordIdentifier.emailSeen,
          KeyWordIdentifier.emailFlagged,
        ],
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailSeen: true,
        KeyWordIdentifier.emailFlagged: true,
      });
    });

    test('does not duplicate \$draft if provided in custom keywords', () {
      final request = buildRequest(
        draftsMailboxId: MailboxId(Id('drafts')),
        keywords: [
          KeyWordIdentifier.emailDraft,
        ],
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailDraft: true,
        KeyWordIdentifier.emailSeen: true,
      });
    });

    test('handles multiple custom keywords correctly', () {
      final request = buildRequest(
        draftsMailboxId: MailboxId(Id('drafts')),
        keywords: [
          KeyWordIdentifier.emailFlagged,
          KeyWordIdentifier.emailAnswered,
          KeyWordIdentifier.emailForwarded,
        ],
      );

      final result = request.createKeywords();

      expect(result, {
        KeyWordIdentifier.emailDraft: true,
        KeyWordIdentifier.emailSeen: true,
        KeyWordIdentifier.emailFlagged: true,
        KeyWordIdentifier.emailAnswered: true,
        KeyWordIdentifier.emailForwarded: true,
      });
    });
  });

  group('generateComposerCache', () {
    CreateEmailRequest makeRequest({String? composerId}) => CreateEmailRequest(
          session: SessionFixtures.aliceSession,
          accountId: AccountFixtures.aliceAccountId,
          emailActionType: EmailActionType.compose,
          ownEmailAddress: 'alice@domain.tld',
          subject: 'Test',
          emailContent: '<p>Hello</p>',
          composerId: composerId,
        );

    for (final isPersistent in [true, false]) {
      for (final isSendingAnonymously in [true, false]) {
        test('keeps isSendingAnonymously $isSendingAnonymously WHEN isPersistent is $isPersistent', () {
          final cache = CreateEmailRequest(
            session: SessionFixtures.aliceSession,
            accountId: AccountFixtures.aliceAccountId,
            emailActionType: EmailActionType.compose,
            ownEmailAddress: 'alice@domain.tld',
            subject: 'Test',
            emailContent: '<p>Hello</p>',
            isSendingAnonymously: isSendingAnonymously,
          ).generateComposerCache(emailCreated: Email(), isPersistent: isPersistent);

          expect(cache.isSendingAnonymously, isSendingAnonymously);
        });
      }
    }

    group('when isPersistent is true', () {
      test('returns ComposerPersistentCache', () {
        final cache = makeRequest().generateComposerCache(
          emailCreated: Email(),
          isPersistent: true,
        );

        expect(cache, isA<ComposerPersistentCache>());
      });

      test('a reply restored from it is sent with the same threading headers', () {
        CreateEmailRequest replyRequest({
          required EmailActionType actionType,
          MessageIdsHeaderValue? messageId,
          MessageIdsHeaderValue? references,
        }) => CreateEmailRequest(
          session: SessionFixtures.aliceSession,
          accountId: AccountFixtures.aliceAccountId,
          emailActionType: actionType,
          ownEmailAddress: 'alice@domain.tld',
          subject: 'Re: Test',
          emailContent: '<p>reply</p>',
          messageId: messageId,
          references: references,
        );
        Email generate(CreateEmailRequest request) => request.generateEmail(
          newEmailContent: request.emailContent,
          newEmailAttachments: {},
          userAgent: '',
          partId: PartId('reply-body'),
        );
        final firstEmail = generate(replyRequest(
          actionType: EmailActionType.reply,
          messageId: MessageIdsHeaderValue({'original@example.com'}),
          references: MessageIdsHeaderValue({'ancestor@example.com'}),
        ));
        final cache = replyRequest(actionType: EmailActionType.reply)
            .generateComposerCache(emailCreated: firstEmail, isPersistent: true) as ComposerPersistentCache;

        final restored = ComposerArguments.fromComposerPersistentCache(cache);
        final sentEmail = generate(replyRequest(
          actionType: restored.emailActionType,
          messageId: restored.messageId,
          references: restored.references,
        ));

        expect(sentEmail.inReplyTo, firstEmail.inReplyTo);
        expect(sentEmail.references, firstEmail.references);
        expect(sentEmail.inReplyTo, isNotNull);
      });

      test('sets actionType to restoreComposerFromPersistentCache', () {
        final cache = makeRequest().generateComposerCache(
          emailCreated: Email(),
          isPersistent: true,
        ) as ComposerPersistentCache;

        expect(cache.actionType, EmailActionType.restoreComposerFromPersistentCache);
      });

      test('sets isCleanClose to false', () {
        final cache = makeRequest().generateComposerCache(
          emailCreated: Email(),
          isPersistent: true,
        ) as ComposerPersistentCache;

        expect(cache.isCleanClose, isFalse);
      });

      test('sets timestampMs to a value within the current second', () {
        final before = DateTime.now().millisecondsSinceEpoch;
        final cache = makeRequest().generateComposerCache(
          emailCreated: Email(),
          isPersistent: true,
        ) as ComposerPersistentCache;
        final after = DateTime.now().millisecondsSinceEpoch;

        expect(cache.timestampMs, isNotNull);
        expect(cache.timestampMs, greaterThanOrEqualTo(before));
        expect(cache.timestampMs, lessThanOrEqualTo(after));
      });

      test('includes the generated email', () {
        final email = Email();
        final cache = makeRequest().generateComposerCache(
          emailCreated: email,
          isPersistent: true,
        );

        expect(cache.email, same(email));
      });

      test('preserves composerId from the request', () {
        const composerId = 'uuid-composer-abc';
        final cache = makeRequest(composerId: composerId).generateComposerCache(
          emailCreated: Email(),
          isPersistent: true,
        );

        expect(cache.composerId, composerId);
      });
    });

    group('when isPersistent is false (default)', () {
      test('returns plain ComposerCache, not ComposerPersistentCache', () {
        final cache = makeRequest().generateComposerCache(emailCreated: Email());

        expect(cache, isA<ComposerCache>());
        expect(cache, isNot(isA<ComposerPersistentCache>()));
      });

      test('preserves displayMode from the request', () {
        final cache = makeRequest().generateComposerCache(emailCreated: Email());

        expect(cache.displayMode, ScreenDisplayMode.normal);
      });
    });
  });

  group('createReplyToRecipients:', () {
    const ownEmail = 'alice@domain.tld';

    CreateEmailRequest buildRequest({
      Identity? identity,
      Set<EmailAddress>? replyToRecipients,
      String ownEmailAddress = ownEmail,
    }) {
      return CreateEmailRequest(
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
        emailActionType: EmailActionType.compose,
        ownEmailAddress: ownEmailAddress,
        subject: 'subject',
        emailContent: 'content',
        identity: identity,
        replyToRecipients: replyToRecipients,
      );
    }

    test(
      'should return own email address without display name '
      'when no identity is set',
    () {
      final request = buildRequest();

      final result = request.createReplyToRecipients();

      expect(result, {EmailAddress(null, ownEmail)});
    });

    test(
      'should return null '
      'when no identity is set and ownEmailAddress is empty',
    () {
      final request = buildRequest(ownEmailAddress: '');

      final result = request.createReplyToRecipients();

      expect(result, isNull);
    });

    test(
      'should return identity email with display name '
      'when identity has no replyTo configured',
    () {
      final identity = Identity(
        name: 'Alice Smith',
        email: ownEmail,
        replyTo: {},
      );
      final request = buildRequest(identity: identity);

      final result = request.createReplyToRecipients();

      expect(result, {EmailAddress('Alice Smith', ownEmail)});
    });

    test(
      'should return identity email with display name '
      'when identity has empty replyTo and email differs from ownEmailAddress',
    () {
      // Regression for #2651: empty reply-to must prefer the selected identity
      // email over the account primary / default-identity address.
      const bobEmail = 'bob@domain.tld';
      const aliceEmail = 'alice@domain.tld';
      final identity = Identity(
        name: 'Alice',
        email: aliceEmail,
        replyTo: {},
      );
      final request = buildRequest(
        identity: identity,
        ownEmailAddress: bobEmail,
      );

      final result = request.createReplyToRecipients();

      expect(result, {EmailAddress('Alice', aliceEmail)});
    });

    test(
      'should preserve explicitly configured replyTo pointing at account primary '
      'when identity replyTo is set to ownEmailAddress',
    () {
      const bobEmail = 'bob@domain.tld';
      const aliceEmail = 'alice@domain.tld';
      final identity = Identity(
        name: 'Alice Smith',
        email: aliceEmail,
        replyTo: {EmailAddress(null, bobEmail)},
      );
      final request = buildRequest(
        identity: identity,
        ownEmailAddress: bobEmail,
      );

      final result = request.createReplyToRecipients();

      expect(result, {EmailAddress('Alice Smith', bobEmail)});
    });

    test(
      'should supplement identity name on replyTo address '
      'when identity replyTo items have no display name',
    () {
      const replyToEmail = 'reply@domain.tld';
      final identity = Identity(
        name: 'Alice Smith',
        email: ownEmail,
        replyTo: {EmailAddress(null, replyToEmail)},
      );
      final request = buildRequest(identity: identity);

      final result = request.createReplyToRecipients();

      expect(result, {EmailAddress('Alice Smith', replyToEmail)});
    });

    test(
      'should preserve existing display name on replyTo address '
      'when replyTo items already have a display name',
    () {
      const replyToEmail = 'reply@domain.tld';
      final identity = Identity(
        name: 'Alice Smith',
        email: ownEmail,
        replyTo: {EmailAddress('Custom Name', replyToEmail)},
      );
      final request = buildRequest(identity: identity);

      final result = request.createReplyToRecipients();

      expect(result, {EmailAddress('Custom Name', replyToEmail)});
    });

    test(
      'should supplement identity name only on items missing display name '
      'when identity replyTo contains mixed items',
    () {
      const namedEmail = 'named@domain.tld';
      const unnamedEmail = 'unnamed@domain.tld';
      final identity = Identity(
        name: 'Alice Smith',
        email: ownEmail,
        replyTo: {
          EmailAddress('Custom Name', namedEmail),
          EmailAddress(null, unnamedEmail),
        },
      );
      final request = buildRequest(identity: identity);

      final result = request.createReplyToRecipients();

      expect(result, {
        EmailAddress('Custom Name', namedEmail),
        EmailAddress('Alice Smith', unnamedEmail),
      });
    });

    test(
      'should return null '
      'when isDraft is true regardless of identity',
    () {
      final identity = Identity(
        name: 'Alice Smith',
        email: ownEmail,
        replyTo: {EmailAddress(null, 'reply@domain.tld')},
      );
      final request = buildRequest(identity: identity);

      final result = request.createReplyToRecipients(isNotReplyTo: true);

      expect(result, isNull);
    });

    test(
      'should return manually set replyToRecipients as-is '
      'when replyToRecipients is provided',
    () {
      final manualReplyTo = {EmailAddress('Bob', 'bob@domain.tld')};
      final identity = Identity(
        name: 'Alice Smith',
        email: ownEmail,
        replyTo: {EmailAddress(null, 'reply@domain.tld')},
      );
      final request = buildRequest(
        identity: identity,
        replyToRecipients: manualReplyTo,
      );

      final result = request.createReplyToRecipients();

      expect(result, manualReplyTo);
    });
  });

  group('restricted distribution:', () {
    CreateEmailRequest buildRequest({
      required bool isRestrictedDistribution,
      MailboxId? draftsMailboxId,
    }) => CreateEmailRequest(
      session: SessionFixtures.aliceSession,
      accountId: AccountFixtures.aliceAccountId,
      emailActionType: EmailActionType.compose,
      ownEmailAddress: 'user@example.com',
      subject: 'subject',
      emailContent: 'content',
      draftsMailboxId: draftsMailboxId,
      isRestrictedDistribution: isRestrictedDistribution,
    );

    Email generate(CreateEmailRequest request) => request.generateEmail(
      newEmailContent: request.emailContent,
      newEmailAttachments: {},
      userAgent: 'userAgent',
      partId: PartId('value'),
    );

    test('should send a restricted message with the dr keyword and the header', () {
      final email = generate(buildRequest(isRestrictedDistribution: true));

      expect(email.keywords, {RestrictedDistribution.keywordIdentifier: true});
      expect(
        email.individualHeaders[RestrictedDistribution.header],
        const TextHeaderValue('true'),
      );
    });

    test('should save the draft of a restricted message with the dr keyword and the header', () {
      final email = generate(buildRequest(
        isRestrictedDistribution: true,
        draftsMailboxId: MailboxId(Id('drafts')),
      ));

      expect(email.keywords, {
        KeyWordIdentifier.emailDraft: true,
        KeyWordIdentifier.emailSeen: true,
        RestrictedDistribution.keywordIdentifier: true,
      });
      expect(email.individualHeaders.containsKey(RestrictedDistribution.header), isTrue);
    });

    test('should send a message without the option untouched', () {
      final email = generate(buildRequest(isRestrictedDistribution: false));

      expect(email.keywords, isNull);
      expect(email.individualHeaders.containsKey(RestrictedDistribution.header), isFalse);
    });

    test('should save a draft without the option without the dr keyword', () {
      final email = generate(buildRequest(
        isRestrictedDistribution: false,
        draftsMailboxId: MailboxId(Id('drafts')),
      ));

      expect(email.keywords?.containsKey(RestrictedDistribution.keywordIdentifier), isFalse);
      expect(email.individualHeaders.containsKey(RestrictedDistribution.header), isFalse);
    });

    test('should tell a restricted request apart from the same request without the option', () {
      expect(
        buildRequest(isRestrictedDistribution: true),
        isNot(buildRequest(isRestrictedDistribution: false)),
      );
      expect(
        buildRequest(isRestrictedDistribution: true),
        buildRequest(isRestrictedDistribution: true),
      );
    });

    group('answering:', () {
      final answering = EmailAnswering(EmailAnswering.answeredKeyword, EmailId(Id('original-1')));

      Email generateDraft(CreateEmailRequest request) => request.generateEmail(
        newEmailContent: request.emailContent,
        newEmailAttachments: {},
        userAgent: 'userAgent',
        partId: PartId('value'),
        isDraft: true,
      );

      CreateEmailRequest buildAnswer({
        MailboxId? draftsMailboxId,
        bool isRequired = false,
        EmailAnswering? answering,
      }) => CreateEmailRequest(
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
        emailActionType: EmailActionType.reply,
        ownEmailAddress: 'user@example.com',
        subject: 'subject',
        emailContent: 'content',
        draftsMailboxId: draftsMailboxId,
        isRestrictedDistribution: isRequired,
        isRestrictedDistributionRequired: isRequired,
        answering: answering,
      );

      test('should write what a draft answers into X-Twake-Answering', () {
        final email = generateDraft(buildAnswer(
          draftsMailboxId: MailboxId(Id('drafts')),
          answering: answering,
        ));

        expect(email.individualHeaders[EmailAnswering.header], const TextHeaderValue(r'$answered original-1'));
      });

      test('should not write X-Twake-Answering WHEN sending', () {
        final email = generate(buildAnswer(answering: answering));

        expect(email.individualHeaders.containsKey(EmailAnswering.header), isFalse);
      });

      test('should not write X-Twake-Answering WHEN the draft answers nothing', () {
        final email = generateDraft(buildAnswer(draftsMailboxId: MailboxId(Id('drafts'))));

        expect(email.individualHeaders.containsKey(EmailAnswering.header), isFalse);
      });

      test('should write the unknown email WHEN a locked draft lost what it answers', () {
        final email = generateDraft(buildAnswer(
          draftsMailboxId: MailboxId(Id('drafts')),
          isRequired: true,
        ));

        expect(
          EmailAnswering.fromEmail(email),
          EmailAnswering.unknown,
        );
      });

      test('should keep what an email answers in the queued request', () {
        expect(buildAnswer(answering: answering).createEmailRequest(emailObject: Email()).answering, answering);
      });

      test('should queue the unknown email WHEN a locked email lost what it answers', () {
        expect(buildAnswer(isRequired: true).createEmailRequest(emailObject: Email()).answering, EmailAnswering.unknown);
      });

      final typed = {EmailAddress(null, 'typed@example.com')};
      final replyToCases = <({String name, Set<EmailAddress>? typed})>[
        (name: 'should not add the Reply-To of the identity', typed: null),
        (name: 'should keep a Reply-To the author typed', typed: typed),
      ];

      for (final replyToCase in replyToCases) {
        test('${replyToCase.name} WHEN the restriction is required', () {
          final request = CreateEmailRequest(
            session: SessionFixtures.aliceSession,
            accountId: AccountFixtures.aliceAccountId,
            emailActionType: EmailActionType.reply,
            ownEmailAddress: 'user@example.com',
            subject: 'subject',
            emailContent: 'content',
            identity: Identity(name: 'Alice', replyTo: {EmailAddress(null, 'reply@example.com')}),
            replyToRecipients: replyToCase.typed,
            isRestrictedDistributionRequired: true,
          );

          expect(request.createReplyToRecipients(), replyToCase.typed);
        });
      }
    });
  });
}
