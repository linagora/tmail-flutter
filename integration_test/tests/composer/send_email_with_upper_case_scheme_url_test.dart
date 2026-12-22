import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/composer/send_email_with_upper_case_scheme_url_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should lower-case only the scheme in the href of a sent autolink',
    scenarioBuilder: ($, robots) => SendEmailWithUpperCaseSchemeUrlScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
