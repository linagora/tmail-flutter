import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/realtime_updates_after_sign_in_again_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep the list and the Inbox counter live after signing out '
        'and in again without reloading',
    scenarioBuilder: ($, robots) => RealtimeUpdatesAfterSignInAgainScenario($, robots),
    tags: [TestTags.web],
  );
}
