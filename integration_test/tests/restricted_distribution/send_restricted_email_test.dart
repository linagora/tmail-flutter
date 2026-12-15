import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/send_restricted_email_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should send the message with the dr keyword and header when restricted distribution is turned on in the composer',
    scenarioBuilder: ($, robots) => SendRestrictedEmailScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
