import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/send_email_with_restriction_turned_off_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should send the message untouched when restricted distribution is turned on then off in the composer',
    scenarioBuilder: ($, robots) => SendEmailWithRestrictionTurnedOffScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
