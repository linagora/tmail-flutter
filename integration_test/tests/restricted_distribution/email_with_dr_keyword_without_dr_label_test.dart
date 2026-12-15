import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/email_with_dr_keyword_without_dr_label_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep Forward and show no banner on an email with dr when the account has no dr label',
    scenarioBuilder: ($, robots) => EmailWithDrKeywordWithoutDrLabelScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
