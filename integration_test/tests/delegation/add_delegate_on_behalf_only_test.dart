import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/delegation/add_delegate_on_behalf_only_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should store send as me for a delegate when the owner sets it while adding and in the list',
    scenarioBuilder: ($, robots) => AddDelegateOnBehalfOnlyScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
