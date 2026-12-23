import 'package:flutter_test/flutter_test.dart';

import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/drive/drive_token_reuse_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'drive_token_reuse',
    scenarioBuilder: DriveTokenReuseScenario.new,
    tags: const [TestTags.android, TestTags.drive],
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
