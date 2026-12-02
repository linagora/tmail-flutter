import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/thread_detail/close_thread_detail_with_escape_in_email_body_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should close the thread detail when pressing Escape inside the email body',
    scenarioBuilder: ($, robots) => CloseThreadDetailWithEscapeInEmailBodyScenario($, robots),
    tags: [TestTags.web],
  );
}
