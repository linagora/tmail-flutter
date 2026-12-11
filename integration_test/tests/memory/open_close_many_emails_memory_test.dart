import 'package:flutter_test/flutter_test.dart' show Timeout;
import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/memory/open_close_many_emails_memory_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should not leak memory after opening and closing many emails',
    scenarioBuilder: ($, robots) => OpenCloseManyEmailsMemoryScenario($, robots),
    tags: [TestTags.web, TestTags.memory],
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
