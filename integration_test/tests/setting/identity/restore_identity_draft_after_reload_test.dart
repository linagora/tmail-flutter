import '../../../base/test_base.dart';
import '../../../models/test_tags.dart';
import '../../../scenarios/setting/identity/restore_identity_draft_after_reload_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description:
        'Should restore the identity name and email after pagehide '
        'when the Profiles page is opened again',
    scenarioBuilder: ($, robots) =>
        RestoreIdentityDraftAfterReloadScenario($, robots),
    tags: [TestTags.web],
  );
}
