import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/load_more_after_new_email_in_short_folder_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep Load more hidden when a new email arrives in a folder shorter than a page',
    scenarioBuilder: ($, robots) => LoadMoreAfterNewEmailInShortFolderScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
