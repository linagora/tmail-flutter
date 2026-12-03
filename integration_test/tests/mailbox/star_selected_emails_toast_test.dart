import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/star_selected_emails_toast_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should show a pluralized toast when starring and unstarring selected emails',
    scenarioBuilder: ($, robots) => StarSelectedEmailsToastScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
