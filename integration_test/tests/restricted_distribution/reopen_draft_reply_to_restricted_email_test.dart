import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/reopen_draft_reply_to_restricted_email_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep restricted distribution locked on when reopening the draft of a reply to a restricted email',
    scenarioBuilder: ($, robots) => ReopenDraftReplyToRestrictedEmailScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
