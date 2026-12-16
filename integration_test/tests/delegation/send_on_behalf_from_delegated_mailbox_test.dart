import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/delegation/send_on_behalf_from_delegated_mailbox_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should send with the delegate as Sender only when the delegate chooses to send on behalf of the owner',
    scenarioBuilder: ($, robots) => SendOnBehalfFromDelegatedMailboxScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
