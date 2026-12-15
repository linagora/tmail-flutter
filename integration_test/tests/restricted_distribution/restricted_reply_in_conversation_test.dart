import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/restricted_reply_in_conversation_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should show the banner and hide Forward only on the restricted message of a conversation',
    scenarioBuilder: ($, robots) => RestrictedReplyInConversationScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
