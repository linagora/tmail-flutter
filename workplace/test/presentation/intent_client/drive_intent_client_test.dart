import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';
import 'package:workplace/presentation/intent_client/drive_intent_creator.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/drive_intent_result.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';

import 'intent_client_fakes.dart';

typedef _Answer = String Function(String id, Map<String, dynamic> data);

void main() {
  late DriveIntentMessageRouter router;
  late FakeRepository repository;
  late List<FakeHost> hosts;
  late _Answer answer;
  late DriveIntentClient client;
  final url = Uri.parse(driveOrigin);

  setUp(() {
    router = fakeRouter();
    repository = FakeRepository();
    hosts = [];
    answer = (id, _) => message('done', id: id, extra: {'document': {'_id': 'f', 'size': 10}});
    client = DriveIntentClient(
      creator: DriveIntentCreator(repository),
      protocol: DriveIntentProtocol(router: router),
      hostFactory: () {
        final id = 'i${repository.counter}';
        final host = FakeHost()
          ..onOpen = (() => scheduleMicrotask(() => send(router, message('ready', id: id))))
          ..onPost = (data) => send(router, answer(id, data));
        hosts.add(host);
        return host;
      },
    );
  });

  group('upload', () {
    test('posts the UPLOAD data and returns the classified file', () async {
      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());

      expect((outcome as DriveUploadSaved).file.fileId, 'f');
      expect(hosts.single.posted.single, containsPair('name', 'a.pdf'));
      expect(hosts.single.posted.single['reference'], {
        'type': 'io.cozy.mails.attachments',
        'id': fakeReference().id,
      });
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

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.cancelled);
      expect(repository.configs, isEmpty);
    });

    test('maps Drive errors: 413 is quota, others upload errors', () async {
      for (final (status, reason) in [
        (413, DriveNotSavedReason.quotaExceeded),
        (500, DriveNotSavedReason.uploadError),
      ]) {
        answer = (id, _) => message('error', id: id, extra: {'error': {'status': status}});
        final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());
        expect((outcome as DriveUploadNotSaved).reason, reason);
      }
    });

    test('a cancel from Drive is cancelled', () async {
      answer = (id, _) => message('cancel', id: id);

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.cancelled);
    });

    final pageError = StateError('page failed');
    final unreachable = isA<DriveUploadNotSaved>()
        .having((value) => value.reason, 'reason', DriveNotSavedReason.unreachable);
    final cancelled = isA<DriveUploadNotSaved>()
        .having((value) => value.reason, 'reason', DriveNotSavedReason.cancelled);
    final timeout = isA<DriveUploadUnconfirmed>()
        .having((value) => value.reason, 'reason', DriveUnconfirmedReason.timeout);
    for (final (description, result, expected) in [
      ('timeout before dispatch is unreachable', const DriveIntentTimedOut(dispatched: false), unreachable),
      ('renderer loss before dispatch is unreachable', const DriveIntentRendererGone(dispatched: false), unreachable),
      (
        'page failure is unreachable and preserves the error',
        DriveIntentPageFailed(pageError),
        unreachable.having((value) => value.error, 'error', same(pageError)),
      ),
      ('abort before dispatch is cancelled', const DriveIntentAborted(dispatched: false), cancelled),
      ('timeout after dispatch is unconfirmed', const DriveIntentTimedOut(dispatched: true), timeout),
      ('abort after dispatch is unconfirmed', const DriveIntentAborted(dispatched: true), timeout),
    ]) {
      test(description, () async {
        final client = DriveIntentClient(
          creator: DriveIntentCreator(repository),
          protocol: _FixedResultProtocol(router: router, result: result),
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
      expect(unconfirmed.dispatchedAt, isNotNull);
      expect(retry, isA<DriveUploadSaved>());
      expect(hosts, hasLength(2));
    });
  });

  group('lookup', () {
    String found(String id, Map<String, dynamic> data) {
      final refs = (data['references'] as List).map((ref) => (ref as Map)['id'] as String);
      return message('done', id: id, extra: {
        'document': {'files': {for (final ref in refs) ref: ref.endsWith('b0') ? {'fileId': 'f0'} : null}},
      });
    }

    test('splits 101 references into 2 intents and keeps null apart from unanswered', () async {
      answer = found;
      final refs = List.generate(101, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs) as DriveLookupAnswered;

      expect(repository.configs, hasLength(2));
      expect(hosts.map((host) => (host.posted.single['references'] as List).length), [100, 1]);
      expect(result.fileIdByRefId[refs.first.id], 'f0');
      expect(result.fileIdByRefId[refs.last.id], isNull);
      expect(result.fileIdByRefId, hasLength(101));
      expect(result.unansweredRefIds, isEmpty);
    });

    test('dedupes references', () async {
      answer = found;

      await client.lookup(fakeSession(), url, [fakeReference(), fakeReference()]);

      expect(hosts.single.posted.single['references'], hasLength(1));
    });

    test('unsupported short-circuits the remaining chunks', () async {
      repository.createErrors.add(WorkplaceIntentUnsupportedException());
      final refs = List.generate(150, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs);

      expect(result, isA<DriveLookupUnsupported>());
      expect(repository.configs, hasLength(1));
    });

    test('a failed chunk leaves only its references unanswered', () async {
      answer = found;
      repository.createErrors.add(DioException(requestOptions: RequestOptions(path: '')));
      final refs = List.generate(101, (index) => fakeReference('b$index'));

      final result = await client.lookup(fakeSession(), url, refs) as DriveLookupAnswered;

      expect(result.unansweredRefIds, hasLength(100));
      expect(result.fileIdByRefId.keys, [refs.last.id]);
    });

    test('a malformed or missing entry is unanswered', () async {
      answer = (id, _) => message('done', id: id, extra: {'document': {'files': {fakeReference('b1').id: null}}});

      final result = await client.lookup(
        fakeSession(),
        url,
        [fakeReference('b1'), fakeReference('b2')],
      ) as DriveLookupAnswered;

      expect(result.fileIdByRefId.keys, [fakeReference('b1').id]);
      expect(result.unansweredRefIds, {fakeReference('b2').id});
    });
  });
}

class _FixedResultProtocol extends DriveIntentProtocol {
  final DriveIntentResult result;

  _FixedResultProtocol({required super.router, required this.result});

  @override
  Future<DriveIntentResult> run(DriveIntentRunRequest request) async => result;
}
