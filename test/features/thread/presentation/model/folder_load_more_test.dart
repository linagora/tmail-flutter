import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/folder_load_more.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/folder_paging.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/loading_more_status.dart';

void main() {
  const pageSize = ThreadConstants.maxCountEmails;

  FolderLoadMore byDate() => FolderLoadMore(collapseThreads: () => false);
  FolderLoadMore byPosition() => FolderLoadMore(collapseThreads: () => true);

  group('FolderLoadMore', () {
    test('starts idle with more to load', () {
      final loadMore = byDate();

      expect(loadMore.state, isA<FolderLoadMoreIdle>());
      expect(loadMore.status, LoadingMoreStatus.idle);
      expect(loadMore.hasMore, isTrue);
    });

    group('endConfirmed', () {
      test('is false while more may be loaded', () {
        expect(byDate().endConfirmed, isFalse);
      });

      test('is true once a read shows the list ended', () {
        expect((byDate()..hasMore = false).endConfirmed, isTrue);
      });

      test('is false after a failed read stopped load-more', () {
        final loadMore = byDate()..stopUntilNextRead();

        expect(loadMore.hasMore, isFalse);
        expect(loadMore.endConfirmed, isFalse);
      });

      test('is true when a read ends the list after a failed one', () {
        final loadMore = byDate()
          ..stopUntilNextRead()
          ..hasMore = false;

        expect(loadMore.endConfirmed, isTrue);
      });
    });

    group('begin', () {
      test('from idle returns a token and runs', () {
        final loadMore = byDate();

        final token = loadMore.begin(const []);

        expect(token, isNotNull);
        expect(loadMore.state, isA<FolderLoadMoreInFlight>());
        expect(loadMore.status, LoadingMoreStatus.running);
        expect(loadMore.accepts(token!.token), isTrue);
      });

      test('from idle with nothing more returns null', () {
        final loadMore = byDate()..hasMore = false;

        expect(loadMore.begin(const []), isNull);
        expect(loadMore.status, LoadingMoreStatus.idle);
      });

      test('while running returns null and keeps the running token', () {
        final loadMore = byDate();
        final token = loadMore.begin(const [])!.token;

        expect(loadMore.begin(const []), isNull);
        expect(loadMore.accepts(token), isTrue);
      });

      test('while held returns null and records the request', () {
        final loadMore = byDate()..holdForRefresh();

        expect(loadMore.begin(const []), isNull);
        expect(loadMore.releaseAfterRefresh(), isTrue);
      });

      test('gives each request its own token', () {
        final loadMore = byDate();
        final first = loadMore.begin(const [])!.token;
        loadMore.pageLoaded(serverCount: pageSize, appendedCount: pageSize);

        final second = loadMore.begin(const [])!.token;

        expect(loadMore.accepts(first), isFalse);
        expect(loadMore.accepts(second), isTrue);
      });
    });

    group('pageLoaded', () {
      test('a full page with new emails completes with more to load', () {
        final loadMore = byDate()..begin(const []);

        loadMore.pageLoaded(serverCount: pageSize, appendedCount: pageSize);

        expect(loadMore.state, isA<FolderLoadMoreDone>());
        expect(loadMore.status, LoadingMoreStatus.completed);
        expect(loadMore.hasMore, isTrue);
      });

      test('a short page ends the folder', () {
        final loadMore = byDate()..begin(const []);

        loadMore.pageLoaded(serverCount: pageSize - 1, appendedCount: pageSize - 1);

        expect(loadMore.hasMore, isFalse);
      });

      test('a full page without new emails ends the folder', () {
        final loadMore = byDate()..begin(const []);

        loadMore.pageLoaded(serverCount: pageSize, appendedCount: 0);

        expect(loadMore.hasMore, isFalse);
      });

      test('drops the running token', () {
        final loadMore = byDate();
        final token = loadMore.begin(const [])!.token;

        loadMore.pageLoaded(serverCount: pageSize, appendedCount: pageSize);

        expect(loadMore.accepts(token), isFalse);
      });
    });

    test('pageFailed completes and allows a retry', () {
      final loadMore = byDate()
        ..hasMore = false
        ..begin(const []);

      loadMore.pageFailed();

      expect(loadMore.state, isA<FolderLoadMoreDone>());
      expect(loadMore.status, LoadingMoreStatus.completed);
      expect(loadMore.hasMore, isTrue);
    });

    group('abort', () {
      test('stops a running request and drops its token', () {
        final loadMore = byDate();
        final token = loadMore.begin(const [])!.token;

        loadMore.abort();

        expect(loadMore.state, isA<FolderLoadMoreIdle>());
        expect(loadMore.status, LoadingMoreStatus.idle);
        expect(loadMore.accepts(token), isFalse);
      });

      test('keeps a completed status', () {
        final loadMore = byDate()..begin(const []);
        loadMore.pageLoaded(serverCount: pageSize, appendedCount: pageSize);

        loadMore.abort();

        expect(loadMore.state, isA<FolderLoadMoreDone>());
        expect(loadMore.status, LoadingMoreStatus.completed);
      });

      test('keeps a hold', () {
        final loadMore = byDate()..holdForRefresh();

        loadMore.abort();

        expect(loadMore.state, isA<FolderLoadMoreDeferred>());
      });
    });

    test('resetList drops the running token and goes idle, keeping hasMore', () {
      final loadMore = byDate()..hasMore = true;
      final token = loadMore.begin(const [])!.token;
      loadMore.hasMore = false;

      loadMore.resetList();

      expect(loadMore.status, LoadingMoreStatus.idle);
      expect(loadMore.accepts(token), isFalse);
      expect(loadMore.hasMore, isFalse);
    });

    group('holdForRefresh', () {
      test('from idle holds with nothing pending', () {
        final loadMore = byDate()..holdForRefresh();

        expect(loadMore.status, LoadingMoreStatus.idle);
        expect(loadMore.releaseAfterRefresh(), isFalse);
      });

      test('while running drops the token and records the dropped request', () {
        final loadMore = byDate();
        final token = loadMore.begin(const [])!.token;

        loadMore.holdForRefresh();

        expect(loadMore.accepts(token), isFalse);
        expect(loadMore.releaseAfterRefresh(), isTrue);
      });

      test('a second hold keeps what the first recorded', () {
        final loadMore = byDate()..begin(const []);
        loadMore.holdForRefresh();

        loadMore.holdForRefresh();

        expect(loadMore.releaseAfterRefresh(), isTrue);
      });
    });

    group('releaseAfterRefresh', () {
      test('goes idle and allows a new request', () {
        final loadMore = byDate()..holdForRefresh();

        loadMore.releaseAfterRefresh();

        expect(loadMore.status, LoadingMoreStatus.idle);
        expect(loadMore.begin(const []), isNotNull);
      });

      test('without a hold changes nothing', () {
        final loadMore = byDate();
        final token = loadMore.begin(const [])!.token;

        expect(loadMore.releaseAfterRefresh(), isFalse);
        expect(loadMore.accepts(token), isTrue);
      });
    });

    group('paging', () {
      List<PresentationEmail> listed(int count) => List.generate(
            count,
            (i) => PresentationEmail(id: EmailId(Id('e$i'))),
          );

      test('by date starts after the oldest listed email', () {
        final emails = listed(3);

        final request = byDate().begin(emails)!;

        expect(request.cursor.oldestEmail, emails.last);
        expect(request.cursor.position, isNull);
      });

      test('by date with nothing listed has no bound', () {
        final request = byDate().begin(const [])!;

        expect(request.cursor.oldestEmail, isNull);
        expect(request.cursor.position, isNull);
      });

      test('collapsed starts after the listed rows', () {
        final request = byPosition().begin(listed(pageSize))!;

        expect(request.cursor.position, pageSize);
        expect(request.cursor.oldestEmail, isNull);
      });

      test('collapsed moves past rows of a page that were not appended', () {
        final loadMore = byPosition()
          ..begin(listed(pageSize));
        loadMore.pageLoaded(serverCount: pageSize, appendedCount: 15);

        final request = loadMore.begin(listed(pageSize + 15))!;

        expect(request.cursor.position, 2 * pageSize);
      });

      /// A collapsed list of one page whose next page held only listed rows.
      FolderLoadMore afterPageOfDuplicates() {
        return byPosition()
          ..begin(listed(pageSize))
          ..pageLoaded(serverCount: pageSize, appendedCount: 0);
      }

      int? nextPosition(FolderLoadMore loadMore) =>
          loadMore.begin(listed(pageSize))!.cursor.position;

      test('collapsed keeps going after a page of duplicates only', () {
        final loadMore = afterPageOfDuplicates();

        expect(loadMore.hasMore, isTrue);
        expect(nextPosition(loadMore), 2 * pageSize);
      });

      test('collapsed ends on a short page', () {
        final loadMore = byPosition()
          ..begin(listed(pageSize));

        loadMore.pageLoaded(serverCount: pageSize - 1, appendedCount: 0);

        expect(loadMore.hasMore, isFalse);
      });

      test('collapsed counts from the listed rows again after a reset', () {
        final loadMore = afterPageOfDuplicates()..resetList();

        expect(nextPosition(loadMore), pageSize);
      });

      test('collapsed counts from the listed rows again after a refresh', () {
        final loadMore = afterPageOfDuplicates()
          ..holdForRefresh()
          ..releaseAfterRefresh();

        expect(nextPosition(loadMore), pageSize);
      });

      test('collapsed counts from the listed rows again once the list is loaded from the top', () {
        final loadMore = afterPageOfDuplicates()..listLoadedFromTop();

        expect(nextPosition(loadMore), pageSize);
      });

      test('a list loaded from the top keeps a refresh hold', () {
        final loadMore = byPosition()
          ..begin(listed(pageSize))
          ..holdForRefresh();

        loadMore.listLoadedFromTop();

        expect(loadMore.state, isA<FolderLoadMoreDeferred>());
        expect(loadMore.releaseAfterRefresh(), isTrue);
      });

      test('a failed collapsed page does not move the offset', () {
        final loadMore = byPosition()
          ..begin(listed(pageSize));

        loadMore.pageFailed();

        expect(
          loadMore.begin(listed(pageSize))!.cursor.position,
          pageSize,
        );
      });

      test('follows the collapse mode on every read', () {
        var collapse = false;
        final loadMore = FolderLoadMore(collapseThreads: () => collapse);

        expect(loadMore.paging, isA<FolderPagingByDate>());
        collapse = true;
        expect(loadMore.paging, isA<FolderPagingByPosition>());
      });

      test('a reset in one mode also resets the other', () {
        var collapse = true;
        final loadMore = FolderLoadMore(collapseThreads: () => collapse)
          ..begin(listed(pageSize))
          ..pageLoaded(serverCount: pageSize, appendedCount: 0);
        collapse = false;

        loadMore.resetList();
        collapse = true;

        expect(nextPosition(loadMore), pageSize);
      });

      group('row keys', () {
        final email = PresentationEmail(
          id: EmailId(Id('e1')),
          threadId: ThreadId(Id('t1')),
        );

        test('by date match by email', () {
          expect(FolderPagingByDate().rowKey(email), email.id);
        });

        test('by position match by thread', () {
          expect(FolderPagingByPosition().rowKey(email), email.threadId);
        });

        test('by position falls back to the email without a thread', () {
          final orphan = PresentationEmail(id: EmailId(Id('e2')));

          expect(FolderPagingByPosition().rowKey(orphan), orphan.id);
        });
      });

      test('only position paging is shifted by a reload from the top', () {
        expect(FolderPagingByPosition().pagesByPosition, isTrue);
        expect(FolderPagingByDate().pagesByPosition, isFalse);
      });
    });
  });
}
