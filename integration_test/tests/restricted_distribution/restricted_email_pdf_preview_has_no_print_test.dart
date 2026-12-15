import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/restricted_distribution/restricted_email_pdf_preview_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should not offer Print in the PDF preview of an email with dr when the account has the dr label',
    scenarioBuilder: ($, robots) => RestrictedEmailPdfPreviewScenario($, robots, hasDrLabel: true),
    tags: [TestTags.web],
  );
}
