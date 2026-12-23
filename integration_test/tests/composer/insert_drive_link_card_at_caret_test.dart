import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/composer/insert_drive_link_card_at_caret_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should insert a Drive link as one whole card wherever the caret is',
    scenarioBuilder: ($, robots) => InsertDriveLinkCardAtCaretScenario($, robots),
    tags: [TestTags.android, TestTags.ios],
  );
}
