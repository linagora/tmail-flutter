import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/search/android_back_closes_search_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description:
        'Should close the search and keep the app open when Android Back is pressed',
    scenarioBuilder: ($, robots) => AndroidBackClosesSearchScenario($, robots),
    tags: [TestTags.android],
  );
}
