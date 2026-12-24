import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:model/email/email_action_type.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';

void main() {
  final drLabel = Label(id: Id('dr'), keyword: KeyWordIdentifier('dr'));
  final workLabel = Label(id: Id('work'), keyword: KeyWordIdentifier('work'));

  group('RestrictedDistribution.hasRestrictedKeyword', () {
    test('should be true for the dr keyword set to true', () {
      expect(
        RestrictedDistribution.hasRestrictedKeyword({KeyWordIdentifier('dr'): true}),
        isTrue,
      );
    });

    test('should be true for the keyword in upper case', () {
      expect(
        RestrictedDistribution.hasRestrictedKeyword({KeyWordIdentifier('DR'): true}),
        isTrue,
      );
    });

    test('should be false for the dr keyword set to false', () {
      expect(
        RestrictedDistribution.hasRestrictedKeyword({KeyWordIdentifier('dr'): false}),
        isFalse,
      );
    });

    test('should be false for a keyword that only contains dr', () {
      expect(
        RestrictedDistribution.hasRestrictedKeyword({KeyWordIdentifier('draft'): true}),
        isFalse,
      );
    });

    test('should be false without keywords', () {
      expect(RestrictedDistribution.hasRestrictedKeyword(null), isFalse);
      expect(RestrictedDistribution.hasRestrictedKeyword({}), isFalse);
    });
  });

  group('RestrictedDistribution.status', () {
    test('should be off without the labels capability, even with the dr label', () {
      expect(
        RestrictedDistribution.status(hasLabelsCapability: false, labels: [drLabel]),
        RestrictedDistributionStatus.off,
      );
    });

    test('should be unknown while the labels are not known', () {
      expect(
        RestrictedDistribution.status(hasLabelsCapability: true, labels: null),
        RestrictedDistributionStatus.unknown,
      );
    });

    test('should be on when the labels hold the dr one, whatever its case', () {
      final upperCaseDrLabel = Label(id: Id('dr'), keyword: KeyWordIdentifier('DR'));

      expect(
        RestrictedDistribution.status(hasLabelsCapability: true, labels: [workLabel, upperCaseDrLabel]),
        RestrictedDistributionStatus.on,
      );
    });

    test('should be off when the labels do not hold the dr one', () {
      expect(
        RestrictedDistribution.status(hasLabelsCapability: true, labels: [workLabel, Label(id: Id('none'))]),
        RestrictedDistributionStatus.off,
      );
      expect(
        RestrictedDistribution.status(hasLabelsCapability: true, labels: []),
        RestrictedDistributionStatus.off,
      );
    });
  });

  group('RestrictedDistribution.isRestrictedEmail', () {
    final drKeywords = {KeyWordIdentifier('dr'): true};

    test('should be true for an email with dr when the feature is on', () {
      expect(
        RestrictedDistribution.isRestrictedEmail(drKeywords, RestrictedDistributionStatus.on),
        isTrue,
      );
    });

    test('should be true for an email with dr while the status is unknown', () {
      expect(
        RestrictedDistribution.isRestrictedEmail(drKeywords, RestrictedDistributionStatus.unknown),
        isTrue,
      );
    });

    test('should be false for an email with dr when the feature is off', () {
      expect(
        RestrictedDistribution.isRestrictedEmail(drKeywords, RestrictedDistributionStatus.off),
        isFalse,
      );
    });

    test('should be false for an email without dr when the feature is on', () {
      expect(
        RestrictedDistribution.isRestrictedEmail(
          {KeyWordIdentifier.emailSeen: true},
          RestrictedDistributionStatus.on,
        ),
        isFalse,
      );
    });
  });

  group('RestrictedDistribution actions', () {
    const actions = [
      EmailActionType.reply,
      EmailActionType.replyAll,
      EmailActionType.forward,
      EmailActionType.printAll,
      EmailActionType.editAsNewEmail,
      EmailActionType.downloadMessageAsEML,
      EmailActionType.labelAs,
    ];

    test('should drop Forward, Print and Edit as new of a restricted email only', () {
      expect(
        RestrictedDistribution.allowedActions(actions, isRestrictedEmail: true),
        [
          EmailActionType.reply,
          EmailActionType.replyAll,
          EmailActionType.downloadMessageAsEML,
          EmailActionType.labelAs,
        ],
      );
    });

    test('should keep every action of an email that is not restricted', () {
      expect(
        RestrictedDistribution.allowedActions(actions, isRestrictedEmail: false),
        actions,
      );
    });

    test('should refuse only the forbidden actions of a restricted email', () {
      for (final action in actions) {
        expect(
          RestrictedDistribution.isActionAllowed(action, isRestrictedEmail: true),
          !RestrictedDistribution.forbiddenActions.contains(action),
          reason: '$action',
        );
        expect(
          RestrictedDistribution.isActionAllowed(action, isRestrictedEmail: false),
          isTrue,
          reason: '$action',
        );
      }
    });
  });

  group('RestrictedDistribution.composerOption', () {
    test('should not offer the option to an account without the feature', () {
      for (final status in [RestrictedDistributionStatus.off, RestrictedDistributionStatus.unknown]) {
        expect(
          RestrictedDistribution.composerOption(status: status, isRestricted: false),
          isNull,
          reason: '$status',
        );
      }
    });

    test('should offer the option, off, to an account with the feature', () {
      expect(
        RestrictedDistribution.composerOption(
          status: RestrictedDistributionStatus.on,
          isRestricted: false,
        ),
        isFalse,
      );
    });

    test('should keep offering the option while it is on, so it can be turned off', () {
      for (final status in RestrictedDistributionStatus.values) {
        expect(
          RestrictedDistribution.composerOption(status: status, isRestricted: true),
          isTrue,
          reason: '$status',
        );
      }
    });
  });

  test('RestrictedDistribution.header should be the header the server reads', () {
    expect(RestrictedDistribution.header.value, 'header:X-Twake-Restricted-Distribution:asText');
  });
}
