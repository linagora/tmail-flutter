import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/email_detailed/french_attachment_size_web_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should show attachment sizes and the team mailbox header in French',
    tags: [TestTags.web],
    scenarioBuilder: ($, robots) => FrenchAttachmentSizeWebScenario($, robots),
  );
}
