import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/load_more_after_listed_email_read_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep Load more hidden when an email of a folder read to its end is marked as read',
    scenarioBuilder: ($, robots) => LoadMoreAfterListedEmailReadScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
