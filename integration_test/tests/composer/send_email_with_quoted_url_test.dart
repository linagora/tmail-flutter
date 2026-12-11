import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/composer/send_email_with_quoted_url_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should end a sent autolink at a double quote',
    scenarioBuilder: ($, robots) => SendEmailWithQuotedUrlScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
