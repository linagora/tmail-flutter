import 'package:flutter_test/flutter_test.dart';

import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/drive/save_one_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'drive_save_one',
    scenarioBuilder: SaveOneScenario.new,
    tags: const [TestTags.android, TestTags.drive],
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
