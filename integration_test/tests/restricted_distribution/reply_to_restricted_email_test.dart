import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/reply_to_restricted_email_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep restricted distribution locked on and send the reply restricted when answering a restricted email',
    scenarioBuilder: ($, robots) => ReplyToRestrictedEmailScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
