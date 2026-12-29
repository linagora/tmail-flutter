import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/permanent_delete_dialog_count_web_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should count one and several mails correctly in the permanent delete dialog',
    tags: [TestTags.web],
    scenarioBuilder: ($, robots) => PermanentDeleteDialogCountWebScenario($, robots),
  );
}
