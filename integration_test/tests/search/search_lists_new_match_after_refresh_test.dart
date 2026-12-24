import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/search/search_lists_new_match_after_refresh_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should list a new match next to the old one while a search is open',
    tags: [TestTags.android, TestTags.ios, TestTags.web],
    scenarioBuilder: ($, robots) =>
        SearchListsNewMatchAfterRefreshScenario($, robots),
  );
}
