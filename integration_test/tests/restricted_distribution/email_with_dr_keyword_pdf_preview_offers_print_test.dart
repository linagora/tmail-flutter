import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/restricted_email_pdf_preview_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should offer Print in the PDF preview of an email with dr when the account has no dr label',
    scenarioBuilder: ($, robots) => RestrictedEmailPdfPreviewScenario($, robots, hasDrLabel: false),
    tags: [TestTags.web],
  );
}
