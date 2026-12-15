import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/restricted_email_hides_forwarding_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should show the restricted distribution banner and hide Forward and Edit as new when the account has the dr label',
    scenarioBuilder: ($, robots) => RestrictedEmailHidesForwardingScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
