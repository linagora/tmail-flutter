import '../../../base/test_base.dart';
import '../../../models/test_tags.dart';
import '../../../scenarios/setting/identity/restore_edited_identity_draft_after_reload_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description:
        'Should keep the unchecked default choice of an edited identity '
        'after pagehide when the draft is restored and saved',
    scenarioBuilder: ($, robots) =>
        RestoreEditedIdentityDraftAfterReloadScenario($, robots),
    tags: [TestTags.web],
  );
}
