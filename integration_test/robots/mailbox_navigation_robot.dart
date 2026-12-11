import 'package:flutter/widgets.dart';
import 'package:patrol/patrol.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';

import '../base/core_robot.dart';
import 'abstract/abstract_mailbox_navigation_robot.dart';

class MailboxNavigationRobot extends CoreRobot implements AbstractMailboxNavigationRobot {
  MailboxNavigationRobot(super.$);

  Future<void> _ensureReady(PatrolFinder finder) async {
    await finder.waitUntilExists();
    await $.scrollUntilVisible(finder: finder);
  }

  @override
  Future<void> openFolder(PatrolFinder finder) async {
    await _ensureReady(finder);
    await finder.tap();
  }

  @override
  Future<void> longPressMailbox(PatrolFinder finder) async {
    await _ensureReady(finder);
    await finder.longPress();
    await $.pumpAndSettle();
  }

  @override
  Future<void> expandMailbox(PatrolFinder finder) async {
    await _ensureReady(finder);
    final expandButton = finder.$(LinagoraSidebarControl);
    await expandButton.waitUntilExists();
    await expandButton.tap();
  }

  @override
  Future<void> tapMailbox(PatrolFinder finder) async {
    await _ensureReady(finder);
    await finder.tap();
    await $.pumpAndSettle(duration: const Duration(seconds: 2));
  }

  @override
  Future<void> pullToRefreshFolders(PatrolFinder topFolder) async {
    await _ensureReady(topFolder);
    await $.tester.drag(topFolder.first, const Offset(0, 400));
    await $.pump(const Duration(seconds: 1));
  }
}
