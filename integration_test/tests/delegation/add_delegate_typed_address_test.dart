import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/delegation/add_delegate_typed_address_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep Add disabled until the typed text is an address the user can add, then add it',
    scenarioBuilder: ($, robots) => AddDelegateTypedAddressScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
