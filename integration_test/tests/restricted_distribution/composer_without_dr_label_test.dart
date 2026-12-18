import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/composer_without_dr_label_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should not offer restricted distribution in the composer when the account has no dr label',
    scenarioBuilder: ($, robots) => ComposerWithoutDrLabelScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
