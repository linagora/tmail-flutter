import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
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
  final sentAt = DateTime.utc(2026);
  final url = Uri.parse(driveOrigin);

  setUp(() {
    repository = FakeRepository();
    hosts = [];
    answer = (id, _) => message('done', id: id, extra: {'document': {'_id': 'f', 'size': 10}});
    client = DriveIntentClient(
      creator: DriveIntentCreator(repository),
      protocol: DriveIntentProtocol(now: () => sentAt),
      hostFactory: () {
        final id = 'i${repository.counter}';
        final host = FakeHost();
        host
          ..onOpen = (() => scheduleMicrotask(() => send(host, message('ready', id: id))))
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
      expect(hosts, isEmpty);
      expect(repository.counter, 0);
    });

    test('a cancel from Drive is cancelled', () async {
      answer = (id, _) => message('cancel', id: id);

      final outcome = await client.upload(fakeSession(), url, fakeUploadRequest());

      expect((outcome as DriveUploadNotSaved).reason, DriveNotSavedReason.cancelled);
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
