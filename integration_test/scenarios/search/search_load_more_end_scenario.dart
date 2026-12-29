import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/email_sort_order_type.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../base/core_robot.dart';
import '../../mixin/collapsed_threads_scenario_mixin.dart';
import '../../models/provisioning_threads.dart';
import '../../utils/search_load_more_gate.dart';
import '../../utils/wait_for_mailbox_ready.dart';

enum SearchLoadMoreCase {
  short(3, 'Stop after three matches'),
  relevance(45, 'Stop after the last relevance page'),
  recent(45, 'Stop after the last date cursor page'),
  empty(0, 'Show the empty view without loading more'),
  missing(25, 'Keep paging when Email/get misses a first-page id'),
  retry(25, 'Keep the first page and retry a failed load-more'),
  growth(19, 'Resume paging when two new matches arrive');

  const SearchLoadMoreCase(this.count, this.description);

  final int count;
  final String description;
}

class SearchLoadMoreEndScenario extends BaseTestScenario
    with CollapsedThreadsScenarioMixin {
  const SearchLoadMoreEndScenario(super.$, super.robots, this.scenario);

  final SearchLoadMoreCase scenario;

  @override
  String get threadSubjectPrefix => 'endsearch${scenario.name}';

  String get _loadMore => AppLocalizations().loadMore;

  @override
  Future<void> runTestLogic() async {
    await waitForMailboxReady();
    final gate = SearchLoadMoreGate(threadSubjectPrefix)
      ..failNext = scenario == SearchLoadMoreCase.retry
      ..omitFirstEmail = scenario == SearchLoadMoreCase.missing;
    final interceptors = Get.find<Dio>().interceptors;
    await threadProvisioner.deleteProvisionedThreads(threadSubjectPrefix);
    try {
      final expected = List.generate(scenario.count, (i) => i + 1);
      final created = await _seed(expected);
      interceptors.add(gate);
      await _search();
      await _checkFirstPage(gate, expected, created);
      await scrollUntilListStopsGrowing();
      expect(listedThreads, unorderedEquals(expected));
      await _scrollToEnd();
      expect(listedThreads, unorderedEquals(expected));
      expect(find.text(_loadMore), findsNothing);
      _checkRequests(gate);
    } finally {
      interceptors.remove(gate);
      dashboardController.searchController.disableAllSearchEmail();
      await threadProvisioner.deleteProvisionedThreads(threadSubjectPrefix);
    }
  }

  Future<CreatedThreads?> _seed(List<int> numbers) async {
    if (numbers.isEmpty) return null;
    final created = await _provision(numbers, DateTime.now().toUtc().subtract(
      const Duration(days: 1),
    ));
    await waitForEmailState(created.state);
    await reloadFolder();
    return created;
  }

  Future<CreatedThreads> _provision(List<int> numbers, DateTime newest) =>
      threadProvisioner.provision(ProvisioningThreads(
        subjectPrefix: threadSubjectPrefix,
        threadNumbers: numbers,
        repliesPerThread: 1,
        newest: newest,
      ));

  Future<void> _search() async {
    final robot = robots.searchRobot();
    await robot.enterKeyword(threadSubjectPrefix);
    dashboardController.searchController.updateSortOrderFilter(
      scenario == SearchLoadMoreCase.recent
          ? EmailSortOrderType.mostRecent
          : EmailSortOrderType.relevance,
    );
    // The usual submit helper waits for a visible email even for zero matches.
    await (robot as CoreRobot).pressEnterOnFocusedField();
    await $.pump();
    if (scenario == SearchLoadMoreCase.empty) {
      await robot.expectEmptyResults();
    } else {
      await waitForStep('search results', () =>
          threadController.isSearchActive && listedThreads.isNotEmpty);
    }
    await waitForLoadMoreIdle();
  }

  Future<void> _checkFirstPage(
    SearchLoadMoreGate gate,
    List<int> expected,
    CreatedThreads? created,
  ) async {
    switch (scenario) {
      case SearchLoadMoreCase.missing:
        expect(gate.missingId, isNotNull);
        expected.removeWhere((number) =>
            created!.emailIds[number]!.single.id.value == gate.missingId);
        expect(expected, hasLength(24));
      case SearchLoadMoreCase.retry:
        if (gate.requests == 0) await _scrollToEnd();
        expect(gate.requests, 1);
        expect(listedThreads, hasLength(20));
        final first = listedThreads;
        await _showLoadMoreButton();
        await $(_loadMore).tap();
        await waitForStep('retry listed all matches', () => listedThreads.length == 25);
        expect(listedThreads.take(20), first);
      case SearchLoadMoreCase.growth:
        expect(listedThreads, unorderedEquals(expected));
        await _provision([20, 21], DateTime.now().toUtc());
        expected.addAll([20, 21]);
        await waitForStep('refresh grew the list', () => listedThreads.length >= 20);
        await waitForLoadMoreIdle();
      default:
        return;
    }
  }

  /// The failed load-more leaves the button on or below the bottom edge. Align
  /// its bottom with the viewport: scrolling to the list end would load by itself.
  Future<void> _showLoadMoreButton() async {
    await Scrollable.ensureVisible(
      $.tester.element(
        find.widgetWithText(OutlinedButton, _loadMore, skipOffstage: false),
      ),
      alignment: 1,
    );
    await $.pumpAndSettle();
  }

  Future<void> _scrollToEnd() async {
    final scroll = threadController.listEmailController;
    if (scroll.hasClients) {
      scroll
        ..jumpTo(0)
        ..jumpTo(scroll.position.maxScrollExtent);
    }
    await waitForLoadMoreIdle();
  }

  void _checkRequests(SearchLoadMoreGate gate) {
    final expected = switch (scenario) {
      SearchLoadMoreCase.short || SearchLoadMoreCase.empty => 0,
      SearchLoadMoreCase.missing || SearchLoadMoreCase.growth => 1,
      _ => 2,
    };
    expect(gate.requests, expected);
    expect(gate.dateRequests, scenario == SearchLoadMoreCase.recent ? 2 : 0);
  }
}
