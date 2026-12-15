import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/restricted_email_list_menu_and_shortcut_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should hide Edit as new in the list menu and ignore the forward shortcut when the email is restricted',
    scenarioBuilder: ($, robots) => RestrictedEmailListMenuAndShortcutScenario($, robots),
    tags: [TestTags.web],
  );
}
