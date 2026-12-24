import '../../base/base_test_scenario.dart';
import '../../mixin/provisioning_label_scenario_mixin.dart';
import '../../robots/abstract/abstract_search_robot.dart';

/// A second match arrives while a one-result search is open. It must be listed
/// next to the first one.
class SearchListsNewMatchAfterRefreshScenario extends BaseTestScenario
    with ProvisioningLabelScenarioMixin {
  const SearchListsNewMatchAfterRefreshScenario(super.$, super.robots);

  static const _searchLabel = 'search-label';

  @override
  Future<void> runTestLogic() async {
    const emailUser = String.fromEnvironment('BASIC_AUTH_EMAIL');

    final AbstractSearchRobot searchRobot = robots.searchRobot();
    final commonRobot = robots.commonRobot();

    final labels = await provisionLabelsByDisplayNames([_searchLabel]);
    final emails = buildEmailsForLabel(
      label: labels.first,
      toEmail: emailUser,
      count: 2,
    );

    await commonRobot.provisionEmail(
      [emails.first],
      requestReadReceipt: false,
    );
    await searchRobot.openSearch();
    await searchRobot.searchByLabel(_searchLabel);
    await searchRobot.expectEmailWithSubjectVisible(emails.first.subject);

    // No manual refresh. On web, auto load-more can also bring it, so only mobile guards the limit.
    await commonRobot.provisionEmail(
      [emails.last],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await searchRobot.expectEmailWithSubjectVisible(emails.last.subject);
    await searchRobot.expectEmailWithSubjectVisible(emails.first.subject);
  }
}
