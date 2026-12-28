import '../../base/base_test_scenario.dart';

class AndroidBackClosesSearchScenario extends BaseTestScenario {
  const AndroidBackClosesSearchScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    final searchRobot = robots.searchRobot();

    await robots.commonRobot().waitForMailboxReady();
    await searchRobot.openSearch();

    await mobileBack($);
    await searchRobot.assertion.expectSearchViewClosed();

    // Opening it again only works while the app is still in the foreground.
    await searchRobot.openSearch();
  }
}
