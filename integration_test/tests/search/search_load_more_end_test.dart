import 'package:flutter_test/flutter_test.dart';

import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/search/search_load_more_end_scenario.dart';

void main() {
  for (final scenario in SearchLoadMoreCase.values) {
    // Each run registers a backend lease and release for its group.
    group(scenario.name, () => _register(scenario));
  }
}

void _register(SearchLoadMoreCase scenario) {
  TestBase().runPatrolTest(
    description: scenario.description,
    tags: [TestTags.web],
    scenarioBuilder: ($, robots) => SearchLoadMoreEndScenario($, robots, scenario),
  );
}
