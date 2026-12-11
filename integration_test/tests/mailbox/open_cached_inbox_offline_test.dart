import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/open_cached_inbox_offline_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should list the cached Inbox emails offline and reload the folders once back online',
    scenarioBuilder: ($, robots) => OpenCachedInboxOfflineScenario($, robots),
    // Patrol toggles Wi-Fi and cellular on Android only, the iOS simulator has no such switch.
    tags: [TestTags.android],
  );
}
