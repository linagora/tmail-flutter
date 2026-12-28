import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/restricted_label_not_assignable_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep the restricted distribution label out of manual label changes when the account has it',
    scenarioBuilder: ($, robots) => RestrictedLabelNotAssignableScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
