import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/refresh_load_more_policy.dart';

void main() {
  PresentationEmail row(String id, {String? thread}) => PresentationEmail(
        id: EmailId(Id(id)),
        threadId: ThreadId(Id(thread ?? 'thread-$id')),
      );

  final listed = [row('a'), row('b'), row('c')];

  bool hasRowsPast({
    required List<PresentationEmail> refreshed,
    List<PresentationEmail> changedInList = const [],
    bool collapseThreads = false,
  }) =>
      RefreshLoadMorePolicy.hasRowsPastFullRefresh(
        listed: listed,
        refreshed: refreshed,
        changedInList: changedInList,
        collapseThreads: collapseThreads,
      );

  group('RefreshLoadMorePolicy.hasRowsPastFullRefresh', () {
    test('is false when the refresh shows the listed rows and every changed row', () {
      expect(hasRowsPast(refreshed: listed, changedInList: [row('a')]), isFalse);
    });

    test('is true when the refresh shows a row that was not listed', () {
      expect(hasRowsPast(refreshed: [row('new'), row('a'), row('b')]), isTrue);
    });

    test('is false when the refresh adds a row but keeps every listed row', () {
      expect(
        hasRowsPast(
          refreshed: [row('new'), ...listed],
          changedInList: [row('new')],
        ),
        isFalse,
      );
    });

    test('is true when a changed row of the list is not in the refresh', () {
      expect(hasRowsPast(refreshed: listed, changedInList: [row('old')]), isTrue);
    });

    test('matches collapsed rows by thread', () {
      expect(
        hasRowsPast(
          refreshed: [row('reply', thread: 'thread-a'), row('b'), row('c')],
          changedInList: [row('reply', thread: 'thread-a')],
          collapseThreads: true,
        ),
        isFalse,
      );
    });

    test('matches rows by email when threads are not collapsed', () {
      expect(
        hasRowsPast(
          refreshed: [row('reply', thread: 'thread-a'), row('b'), row('c')],
        ),
        isTrue,
      );
    });
  });
}
