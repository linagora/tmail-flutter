import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/delegation/sent_by_when_owner_limits_send_as_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should show the delegate as Sent by when the owner allows only sending on behalf',
    scenarioBuilder: ($, robots) => SentByWhenOwnerLimitsSendAsScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
