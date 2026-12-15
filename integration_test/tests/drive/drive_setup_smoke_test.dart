import 'package:flutter_test/flutter_test.dart';

import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/drive/drive_setup_smoke_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'drive_setup_smoke',
    scenarioBuilder: DriveSetupSmokeScenario.new,
    tags: const [TestTags.android, TestTags.drive],
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
