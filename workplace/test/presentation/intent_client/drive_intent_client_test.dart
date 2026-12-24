import 'dart:async';

import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';
import 'package:workplace/presentation/intent_client/drive_intent_creator.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/drive_intent_result.dart';

import 'intent_client_fakes.dart';

typedef _Answer = String Function(String id, Map<String, dynamic> data);

void main() {
  late FakeRepository repository;
  late List<FakeHost> hosts;
  late _Answer answer;
  late DriveIntentClient client;
  late bool driveSendsReady;
  final sentAt = DateTime.utc(2026);
  final url = Uri.parse(driveOrigin);

  setUp(() {
    repository = FakeRepository();
    hosts = [];
    driveSendsReady = true;
    answer = (id, _) => message('done', id: id, extra: {'document': {'_id': 'f', 'size': 10}});
    client = DriveIntentClient(
      creator: DriveIntentCreator(repository),
      protocol: DriveIntentProtocol(now: () => sentAt),
      hostFactory: () {
        final id = 'i${repository.counter}';
        final host = FakeHost();
        host
          ..onOpen = (() {
            if (driveSendsReady) scheduleMicrotask(() => send(host, message('ready', id: id)));
          })
          ..onPost = (data) => send(host, answer(id, data));
        hosts.add(host);
        return host;
      },
    );
  });

  group('upload', () {
    test('posts the UPLOAD data and returns the classified file', () async {
      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());

      expect((outcome as DriveUploadSavedUnreferenced).file.fileId, 'f');
      expect(hosts.single.posted.single, containsPair('name', 'a.pdf'));
      expect(hosts.single.posted.single, containsPair('folderId', 'io.cozy.apps/mail'));
      expect(
        hosts.single.posted.single,
        containsPair('url', fakeUploadRequest().url.toString()),
      );
      expect(hosts.single.posted.single['reference'], {
        'type': 'io.cozy.mails.attachments',
        'id': fakeReference().id,
      });
    });

    test('uses the post timestamp when Drive returns a malformed document', () async {
      answer = (id, _) => message('done', id: id);

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest()) as DriveUploadUnconfirmed;

      expect(outcome.reason, DriveUnconfirmedReason.malformed);
      expect(outcome.dispatchedAt, sentAt);
    });

    test('maps creation failures to not saved', () async {
      final cases = {
        WorkplaceIntentUnsupportedException(): DriveNotSavedReason.unsupported,
        WorkplaceIntentForbiddenException(): DriveNotSavedReason.forbidden,
        StateError('x'): DriveNotSavedReason.unreachable,
      };
      for (final entry in cases.entries) {
        repository.createErrors.add(entry.key);
        final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());
        expect((outcome as DriveUploadNotSaved).reason, entry.value);
      }
      expect(hosts, isEmpty);
    });

    test('an already cancelled signal creates no intent', () async {
      final cancel = DriveIntentCancelSignal()..cancel();

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest(), cancel: cancel);

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.stopped);
      expect(repository.configs, isEmpty);
    });

    test('maps Drive errors: 413 is quota, others upload errors', () async {
      for (final (status, reason) in [
        (413, DriveNotSavedReason.quotaExceeded),
        (500, DriveNotSavedReason.uploadError),
      ]) {
        answer = (id, _) => message('error', id: id, extra: {'error': {'status': status}});
        final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());
        final notSaved = outcome as DriveUploadNotSaved;
        expect(notSaved.reason, reason);
        expect((notSaved.error as DriveIntentErrorException).status, status);
        expect(notSaved.dispatchedAt, sentAt);
      }
    });

    test('runs the UPLOAD with a 60 second result deadline', () async {
      final protocol = _FixedResultProtocol(result: const DriveIntentUnsent(DriveIntentCut.timeout));
      final client = DriveIntentClient(
        creator: DriveIntentCreator(repository),
        protocol: protocol,
        hostFactory: FakeHost.new,
      );

      await client.upload(fakeSession(), url, fakeUploadRequest());

      expect(protocol.requests.single.resultTimeout, const Duration(seconds: 60));
    });

    test('an invalid reference is not saved and creates no intent', () async {
      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest(blob: 'x:y'));

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.uploadError);
      expect(outcome.dispatchedAt, isNull);
      expect(hosts, isEmpty);
      expect(repository.counter, 0);
    });

    test('a cancel from Drive is cancelled', () async {
      answer = (id, _) => message('cancel', id: id);

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.cancelled);
      expect(outcome.dispatchedAt, sentAt);
    });

    final pageError = StateError('page failed');
    final unreachable = isA<DriveUploadNotSaved>()
        .having((value) => value.reason, 'reason', DriveNotSavedReason.unreachable);
    final stopped = isA<DriveUploadNotSaved>()
        .having((value) => value.reason, 'reason', DriveNotSavedReason.stopped);
    final unconfirmed = isA<DriveUploadUnconfirmed>()
        .having((value) => value.dispatchedAt, 'dispatchedAt', sentAt);
    for (final (description, result, expected) in [
      ('timeout before posting is unreachable', const DriveIntentUnsent(DriveIntentCut.timeout), unreachable),
      ('renderer loss before posting is unreachable', const DriveIntentUnsent(DriveIntentCut.rendererGone), unreachable),
      (
        'page failure is unreachable and preserves the error',
        DriveIntentPageFailed(pageError),
        unreachable.having((value) => value.error, 'error', same(pageError)),
      ),
      ('page failure cut before posting is unreachable', const DriveIntentUnsent(DriveIntentCut.pageFailed), unreachable),
      (
        'page failure after posting is unconfirmed with the dispatch time',
        DriveIntentUnanswered(DriveIntentCut.pageFailed, sentAt),
        unconfirmed.having((value) => value.reason, 'reason', DriveUnconfirmedReason.unverifiable),
      ),
      ('stop before posting is stopped', const DriveIntentUnsent(DriveIntentCut.stopped), stopped),
      (
        'timeout after posting is unconfirmed',
        DriveIntentUnanswered(DriveIntentCut.timeout, sentAt),
        unconfirmed.having((value) => value.reason, 'reason', DriveUnconfirmedReason.timeout),
      ),
      (
        'stop after posting is unconfirmed',
        DriveIntentUnanswered(DriveIntentCut.stopped, sentAt),
        unconfirmed.having((value) => value.reason, 'reason', DriveUnconfirmedReason.stopped),
      ),
    ]) {
      test(description, () async {
        final client = DriveIntentClient(
          creator: DriveIntentCreator(repository),
          protocol: _FixedResultProtocol(result: result),
          hostFactory: FakeHost.new,
        );
        expect(await client.upload(fakeSession(), url, fakeUploadRequest()), expected);
      });
    }

    test('a lost renderer after dispatch is unconfirmed with the dispatch time, on a new host next time', () async {
      answer = (id, _) {
        Timer.run(hosts.last.onRendererGone!);
        return '{}';
      };
      final lost = await client.upload(fakeSession(), url, fakeUploadRequest());
      answer = (id, _) => message('done', id: id, extra: {'document': {'_id': 'f', 'size': 10}});
      final retry = await client.upload(fakeSession(), url, fakeUploadRequest());

      final unconfirmed = lost as DriveUploadUnconfirmed;
      expect(unconfirmed.reason, DriveUnconfirmedReason.rendererGone);
      expect(unconfirmed.dispatchedAt, sentAt);
      expect(retry, isA<DriveUploadSavedUnreferenced>());
      expect(hosts, hasLength(2));
    });
  });

  group('upload over the real protocol', () {
    String noReply(String id, Map<String, dynamic> data) => 'not a Drive message';

    test('Drive echoing the sent reference with the right size is saved, and the host is closed', () async {
      answer = (id, data) => message('done', id: id, extra: {
            'document': {
              '_id': 'f',
              'size': 10,
              'relationships': {
                'referenced_by': {'data': [data['reference']]},
              },
            },
          });

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());

      expect((outcome as DriveUploadSaved).file.fileId, 'f');
      await pumpEventQueue();
      expect(hosts.single.closeCount, 1);
    });

    test('a stop before Drive is ready posts nothing and is not saved', () async {
      driveSendsReady = false;
      final cancel = DriveIntentCancelSignal();

      final pending = client.upload(fakeSession(), url, fakeUploadRequest(), cancel: cancel);
      await pumpEventQueue();
      cancel.cancel();
      final outcome = await pending;

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.stopped);
      expect(hosts.single.posted, isEmpty);
      await pumpEventQueue();
      expect(hosts.single.closeCount, 1);
    });

    test('a stop after the data was posted is unconfirmed with the post time', () async {
      answer = noReply;
      final cancel = DriveIntentCancelSignal();

      final pending = client.upload(fakeSession(), url, fakeUploadRequest(), cancel: cancel);
      await pumpEventQueue();
      expect(hosts.single.posted, hasLength(1));
      cancel.cancel();
      final outcome = await pending as DriveUploadUnconfirmed;

      expect(outcome.reason, DriveUnconfirmedReason.stopped);
      expect(outcome.dispatchedAt, sentAt);
      await pumpEventQueue();
      expect(hosts.single.closeCount, 1);
    });

    testWidgets('no answer within 60 s of the post is unconfirmed, not earlier', (tester) async {
      answer = noReply;
      DriveUploadOutcome? outcome;
      unawaited(client.upload(fakeSession(), url, fakeUploadRequest()).then((value) => outcome = value));

      await tester.pump(const Duration(seconds: 59));
      expect(hosts.single.posted, hasLength(1));
      expect(outcome, isNull);
      await tester.pump(const Duration(seconds: 1));

      expect((outcome as DriveUploadUnconfirmed).reason, DriveUnconfirmedReason.timeout);
      expect((outcome as DriveUploadUnconfirmed).dispatchedAt, sentAt);
    });

    testWidgets('Drive never ready within 20 s is not saved and nothing is posted', (tester) async {
      driveSendsReady = false;
      DriveUploadOutcome? outcome;
      unawaited(client.upload(fakeSession(), url, fakeUploadRequest()).then((value) => outcome = value));

      await tester.pump(const Duration(seconds: 20));

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.unreachable);
      expect(hosts.single.posted, isEmpty);
    });

    test('a Drive error after the post is not saved even though data was sent', () async {
      answer = (id, _) => message('error', id: id, extra: {'error': {'status': 502, 'message': 'could not download SourceURL'}});

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest()) as DriveUploadNotSaved;

      expect(outcome.reason, DriveNotSavedReason.uploadError);
      expect((outcome.error as DriveIntentErrorException).message, 'could not download SourceURL');
    });

    test('saves one after another open one page each, and each page closes before the next opens', () async {
      final closedBeforeOpen = <List<int>>[];
      client = DriveIntentClient(
        creator: DriveIntentCreator(repository),
        protocol: DriveIntentProtocol(now: () => sentAt),
        hostFactory: () {
          closedBeforeOpen.add([for (final host in hosts) host.closeCount]);
          final id = 'i${repository.counter}';
          final host = FakeHost();
          host
            ..onOpen = (() => scheduleMicrotask(() => send(host, message('ready', id: id))))
            ..onPost = (data) => send(host, answer(id, data));
          hosts.add(host);
          return host;
        },
      );
      final stop = DriveIntentCancelSignal();

      for (var i = 0; i < 3; i++) {
        await client.upload(fakeSession(), url, fakeUploadRequest(), cancel: stop);
      }
      await pumpEventQueue();

      expect(hosts, hasLength(3));
      expect(closedBeforeOpen, [
        <int>[],
        [1],
        [1, 1],
      ]);
      expect(hosts.map((host) => host.closeCount), [1, 1, 1]);
    });
  });

  group('lookup', () {
    String found(String id, Map<String, dynamic> data) {
      final refs = (data['references'] as List).map((ref) => (ref as Map)['id'] as String);
      return message('done', id: id, extra: {
        'document': {'files': {for (final ref in refs) ref: ref.endsWith('b0') ? {'fileId': 'f0'} : null}},
      });
    }

    test('empty input creates no intent', () async {
      final result = await client.lookup(fakeSession(), url, []) as DriveLookupAnswered;

      expect(result.fileIdByRefId, isEmpty);
      expect(result.unanswered, isEmpty);
      expect(repository.configs, isEmpty);
    });

    test('100 references fit in one intent', () async {
      answer = found;
      final refs = List.generate(100, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs) as DriveLookupAnswered;

      expect(repository.configs, hasLength(1));
      expect(hosts.single.posted.single['references'], hasLength(100));
      expect(result.fileIdByRefId, hasLength(100));
      expect(result.unanswered, isEmpty);
    });

    test('splits 101 references into 2 intents with one host each', () async {
      answer = found;
      final refs = List.generate(101, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs) as DriveLookupAnswered;

      expect(repository.configs, hasLength(2));
      expect(hosts.map((host) => (host.posted.single['references'] as List).length), [100, 1]);
      expect(result.fileIdByRefId[refs.first.id], 'f0');
      expect(result.fileIdByRefId, containsPair(refs.last.id, null));
      expect(result.fileIdByRefId, hasLength(101));
      expect(result.unanswered, isEmpty);
    });

    test('later chunks use the same session with its renewed token', () async {
      answer = found;
      repository.createErrors.add(DioException(
        requestOptions: RequestOptions(path: ''),
        response: Response(statusCode: 403, requestOptions: RequestOptions(path: '')),
      ));
      final session = fakeSession();
      final refs = List.generate(101, (index) => fakeReference('b$index'));

      await client.lookup(session, url, refs);

      expect(repository.tokens, ['t0', 't1', 't1']);
      expect((session.mode as BearerTokenAccessMode).accessToken, 't1');
      expect(hosts, hasLength(2));
    });

    test('dedupes references before chunking', () async {
      answer = found;
      final refs = List.generate(100, (index) => fakeReference('b$index'));

      await client.lookup(fakeSession(), url, [...refs, fakeReference('b0')]);

      expect(hosts.single.posted.single['references'], hasLength(100));
    });

    test('unsupported short-circuits the remaining chunks', () async {
      repository.createErrors.add(WorkplaceIntentUnsupportedException());
      final refs = List.generate(150, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs);

      expect(result, isA<DriveLookupUnsupported>());
      expect(repository.configs, hasLength(1));
      expect(hosts, isEmpty);
    });

    test('a failed chunk leaves only its references unanswered', () async {
      answer = found;
      repository.createErrors.add(DioException(requestOptions: RequestOptions(path: '')));
      final refs = List.generate(101, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs) as DriveLookupAnswered;

      expect(result.unanswered, {
        for (final ref in refs.take(100)) ref.id: DriveLookupGap.failed,
      });
      expect(result.fileIdByRefId, {refs.last.id: null});
    });

    testWidgets('times out 30 seconds after posting', (tester) async {
      answer = (_, _) => '{}';
      final reference = fakeReference();
      DriveLookupAnswered? result;
      unawaited(client.lookup(fakeSession(), url, [reference]).then((value) {
        result = value as DriveLookupAnswered;
      }));

      await tester.pump();
      expect(hosts.single.posted, hasLength(1));
      await tester.pump(const Duration(seconds: 29));
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(result?.unanswered, {reference.id: DriveLookupGap.timeout});
    });

    test('cancelling after the first chunk stops the remaining references', () async {
      final cancel = DriveIntentCancelSignal();
      answer = (id, data) {
        final response = found(id, data);
        scheduleMicrotask(cancel.cancel);
        return response;
      };
      final refs = List.generate(101, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs, cancel: cancel) as DriveLookupAnswered;

      expect(result.fileIdByRefId, hasLength(100));
      expect(result.unanswered, {refs.last.id: DriveLookupGap.stopped});
      expect(repository.configs, hasLength(1));
    });

    test('cancelling while a chunk waits for its answer stops it at once', () async {
      answer = (_, _) => '{}';
      final cancel = DriveIntentCancelSignal();
      final reference = fakeReference();

      final pending = client.lookup(fakeSession(), url, [reference], cancel: cancel);
      await pumpEventQueue();
      expect(hosts.single.posted, hasLength(1));
      cancel.cancel();
      final result = await pending.timeout(const Duration(seconds: 1)) as DriveLookupAnswered;

      expect(result.unanswered, {reference.id: DriveLookupGap.stopped});
    });

    for (final (description, outcome, gap) in [
      ('timeout before posting', const DriveIntentUnsent(DriveIntentCut.timeout), DriveLookupGap.timeout),
      ('timeout after posting', DriveIntentUnanswered(DriveIntentCut.timeout, sentAt), DriveLookupGap.timeout),
      ('renderer loss before posting', const DriveIntentUnsent(DriveIntentCut.rendererGone), DriveLookupGap.failed),
      ('renderer loss after posting', DriveIntentUnanswered(DriveIntentCut.rendererGone, sentAt), DriveLookupGap.failed),
      ('stop before posting', const DriveIntentUnsent(DriveIntentCut.stopped), DriveLookupGap.stopped),
      ('stop after posting', DriveIntentUnanswered(DriveIntentCut.stopped, sentAt), DriveLookupGap.stopped),
      ('Drive error', const DriveIntentErrored(), DriveLookupGap.failed),
      ('page failure', DriveIntentPageFailed(StateError('page failed')), DriveLookupGap.failed),
      ('Drive cancellation', const DriveIntentCancelledByDrive(), DriveLookupGap.failed),
    ]) {
      test('maps $description to ${gap.name}', () async {
        final client = DriveIntentClient(
          creator: DriveIntentCreator(repository),
          protocol: _FixedResultProtocol(result: outcome),
          hostFactory: FakeHost.new,
        );
        final reference = fakeReference();

        final result = await client.lookup(fakeSession(), url, [reference]) as DriveLookupAnswered;

        expect(result.fileIdByRefId, isEmpty);
        expect(result.unanswered, {reference.id: gap});
      });
    }

    test('rejects every unique reference if one is invalid', () async {
      final valid = fakeReference();
      final invalid = fakeReference('invalid/blob');

      final result = await client.lookup(
        fakeSession(), url, [valid, invalid, valid],
      ) as DriveLookupAnswered;

      expect(result.fileIdByRefId, isEmpty);
      expect(result.unanswered, {
        valid.id: DriveLookupGap.rejected,
        invalid.id: DriveLookupGap.rejected,
      });
      expect(repository.configs, isEmpty);
      expect(hosts, isEmpty);
    });

    test('keeps an explicit null apart from a missing reference', () async {
      final present = fakeReference('b1');
      final missing = fakeReference('b2');
      answer = (id, _) => message('done', id: id, extra: {'document': {'files': {present.id: null}}});

      final result = await client.lookup(fakeSession(), url, [present, missing]) as DriveLookupAnswered;

      expect(result.fileIdByRefId, {present.id: null});
      expect(result.unanswered, {missing.id: DriveLookupGap.failed});
    });

    test('a malformed entry fails the whole chunk', () async {
      final valid = fakeReference('b1');
      final malformed = fakeReference('b2');
      answer = (id, _) => message('done', id: id, extra: {
        'document': {'files': {valid.id: null, malformed.id: {'fileId': ''}}},
      });

      final result = await client.lookup(fakeSession(), url, [valid, malformed]) as DriveLookupAnswered;

      expect(result.fileIdByRefId, isEmpty);
      expect(result.unanswered, {
        valid.id: DriveLookupGap.failed,
        malformed.id: DriveLookupGap.failed,
      });
    });

    test('a malformed answer leaves a warning', () async {
      final logger = _CapturingLogger();
      AppLoggerRegistry.instance.registerHandler(logger);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      final reference = fakeReference('b1');
      answer = (id, _) => message('done', id: id, extra: {
        'document': {'files': {reference.id: {'fileId': ''}}},
      });

      await client.lookup(fakeSession(), url, [reference]);

      expect(logger.records.where((record) => record.level == Level.warning), hasLength(1));
    });

    test('a failed chunk creation leaves a warning', () async {
      final logger = _CapturingLogger();
      AppLoggerRegistry.instance.registerHandler(logger);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      repository.createErrors.add(DioException(requestOptions: RequestOptions(path: '')));

      final result = await client.lookup(fakeSession(), url, [fakeReference('b1')]) as DriveLookupAnswered;

      expect(result.unanswered.values, [DriveLookupGap.failed]);
      expect(logger.records.where((record) => record.level == Level.warning), hasLength(1));
    });

    for (final (description, error) in [
      ('a refused token', WorkplaceTokenUnavailableException('exchange failed')),
      ('a forbidden intent', WorkplaceIntentForbiddenException()),
    ]) {
      test('a chunk creation failing on $description stays a warning', () async {
        final logger = _CapturingLogger();
        AppLoggerRegistry.instance.registerHandler(logger);
        addTearDown(AppLoggerRegistry.instance.resetForTesting);
        repository.createErrors.add(error);

        final result = await client.lookup(fakeSession(), url, [fakeReference('b1')]) as DriveLookupAnswered;

        expect(result.unanswered.values, [DriveLookupGap.failed]);
        expect(logger.records.where((record) => record.level == Level.warning), hasLength(1));
        expect(logger.records.where((record) => record.level == Level.error), isEmpty);
      });
    }

    test('an unexpected chunk creation failure is reported as an error with its stack', () async {
      final logger = _CapturingLogger();
      AppLoggerRegistry.instance.registerHandler(logger);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      final bug = StateError('bug while creating the intent');
      repository.createErrors.add(bug);

      final result = await client.lookup(fakeSession(), url, [fakeReference('b1')]) as DriveLookupAnswered;

      expect(result.unanswered.values, [DriveLookupGap.failed]);
      final errors = logger.records.where((record) => record.level == Level.error).toList();
      expect(errors, hasLength(1));
      expect(errors.single.exception, same(bug));
      expect(errors.single.stackTrace, isNotNull);
      expect(errors.single.stackTrace, bug.stackTrace);
    });
  });
}

class _CapturingLogger extends LogHandler {
  final records = <LogRecord>[];

  @override
  void handle(LogRecord record) => records.add(record);
}

class _FixedResultProtocol extends DriveIntentProtocol {
  final DriveIntentResult result;

  final List<DriveIntentRunRequest> requests = [];

  _FixedResultProtocol({required this.result});

  @override
  Future<DriveIntentResult> run(DriveIntentRunRequest request) async {
    requests.add(request);
    return result;
  }
}
