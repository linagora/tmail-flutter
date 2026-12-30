import '../../base/test_base.dart';
import '../../scenarios/email_detailed/archive_hidden_for_team_mailbox_email_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Archive is hidden for a message in the team INBOX',
    scenarioBuilder: ($, robots) => ArchiveHiddenForTeamMailboxEmailScenario($, robots),
  );
}
