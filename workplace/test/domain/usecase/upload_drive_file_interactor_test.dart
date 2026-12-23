import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/datasource_impl/workplace_request_executor.dart';
import 'package:workplace/domain/entity/drive_shared_file.dart';
import 'package:workplace/domain/entity/drive_uploaded_file.dart';
import 'package:workplace/domain/entity/workplace_upload_file_spec.dart';
import 'package:workplace/domain/entity/workplace_upload_source.dart';
import 'package:workplace/domain/entity/workplace_upload_transfer.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/domain/usecase/upload_drive_file_interactor.dart';

import '../../test_utils/bearer_mode.dart';

class _StubUploadSource implements WorkplaceUploadSource {
  const _StubUploadSource();

  @override
  Object? get requestData => 'bytes';

  @override
  Map<String, dynamic> get dioExtra => const {};
}

/// Records the token check, upload and share-link calls; [checkError] fails the check, [uploadError] makes the upload
/// fail, [linkError] makes the share link fail, and [onUploaded] runs once the
/// upload has succeeded, [onLinkRequested] runs once the link is requested.
class _RecordingRepository extends Fake implements WorkplaceRepository {
  final Object? checkError;
  final void Function()? onChecked;
  final calls = <String>[];
  WorkplaceRequestContext? checkContext;
  final Object? uploadError;
  final Object? linkError;
  final void Function()? onUploaded;
  final void Function()? onLinkRequested;
  WorkplaceRequestContext? uploadContext;
  WorkplaceUploadFileSpec? uploadSpec;
  WorkplaceUploadTransfer? uploadTransfer;
  WorkplaceRequestContext? linkContext;
  String? linkFileId;

  _RecordingRepository({this.checkError, this.onChecked, this.uploadError, this.linkError, this.onUploaded, this.onLinkRequested});

  @override
  Future<bool> hasFlatSubdomains(WorkplaceRequestContext context) async {
    calls.add('check');
    checkContext = context;
    onChecked?.call();
    await Future<void>.delayed(Duration.zero);
    if (checkError != null) throw checkError!;
    return false;
  }

  @override
  Future<DriveUploadedFile> uploadFile({
    required WorkplaceRequestContext context,
    required WorkplaceUploadFileSpec spec,
    WorkplaceUploadTransfer transfer = const WorkplaceUploadTransfer(),
  }) async {
    calls.add('upload');
    uploadContext = context;
    uploadSpec = spec;
    uploadTransfer = transfer;
    if (uploadError != null) throw uploadError!;
    onUploaded?.call();
    await Future<void>.delayed(Duration.zero);
    return const DriveUploadedFile(fileId: 'file-1', name: 'report (1).pdf');
  }

  @override
  Future<Uri> createShareLink({
    required WorkplaceRequestContext context,
    required String fileId,
  }) async {
    linkContext = context;
    linkFileId = fileId;
    onLinkRequested?.call();
    await Future<void>.delayed(Duration.zero);
    if (linkError != null) throw linkError!;
    return Uri.parse('https://user-drive.example.com/public?sharecode=abc123');
  }
}

void main() {
  final context = WorkplaceRequestContext(
    platformUrl: Uri.parse('https://user.example.com'),
    accessMode: bearerMode('test-token'),
  );
  const spec = WorkplaceUploadFileSpec(
    fileName: 'report.pdf',
    mimeType: 'application/pdf',
    fileSize: 1234,
    source: _StubUploadSource(),
  );

  Future<void> expectCancelled(_RecordingRepository repository, Future<void> cancelSignal) {
    return expectLater(
      UploadDriveFileInteractor(repository)
          .execute(context: context, spec: spec, cancelSignal: cancelSignal),
      throwsA(isA<WorkplaceUploadCancelledException>()),
    );
  }

  group('UploadDriveFileInteractor::execute::', () {
    test('uploads with the long timeout and the cancel signal, then links the uploaded file', () async {
      final repository = _RecordingRepository();
      final cancelSignal = Completer<void>().future;

      final shared = await UploadDriveFileInteractor(repository).execute(
        context: context,
        spec: spec,
        cancelSignal: cancelSignal,
      );

      expect(repository.uploadTransfer?.timeout, equals(const Duration(minutes: 30)));
      expect(repository.uploadTransfer?.cancelSignal, same(cancelSignal));
      expect(repository.linkContext, same(context));
      expect(repository.linkFileId, equals('file-1'));
      expect(shared.link.toString(), equals('https://user-drive.example.com/public?sharecode=abc123'));
      expect(shared.name, equals('report (1).pdf'));
    });

    test('checks the token with the caller context before the upload', () async {
      final repository = _RecordingRepository();

      await UploadDriveFileInteractor(repository).execute(context: context, spec: spec);

      expect(repository.calls, ['check', 'upload']);
      expect(repository.checkContext, same(context));
    });

    test('uploads nothing when the token check fails', () async {
      final repository = _RecordingRepository(checkError: StateError('refused'));

      await expectLater(
        UploadDriveFileInteractor(repository).execute(context: context, spec: spec),
        throwsA(isA<StateError>()),
      );
      expect(repository.calls, ['check']);
    });

    test('uploads nothing when cancelled during the token check', () async {
      final cancel = Completer<void>();
      final repository = _RecordingRepository(onChecked: cancel.complete);

      await expectCancelled(repository, cancel.future);

      expect(repository.calls, ['check']);
    });

    test('forwards upload progress to onProgress', () async {
      final repository = _RecordingRepository();
      final progress = <List<int>>[];

      await UploadDriveFileInteractor(repository).execute(
        context: context,
        spec: spec,
        onProgress: (count, total) => progress.add([count, total]),
      );
      repository.uploadTransfer?.onProgress?.call(512, 1234);

      expect(progress, equals([[512, 1234]]));
    });

    test('sends no progress callback when onProgress is null', () async {
      final repository = _RecordingRepository();

      await UploadDriveFileInteractor(repository).execute(context: context, spec: spec);

      expect(repository.uploadTransfer?.onProgress, isNull);
    });

    test('does not mint a link when the upload fails', () async {
      final repository = _RecordingRepository(uploadError: StateError('upload failed'));

      await expectLater(
        UploadDriveFileInteractor(repository).execute(context: context, spec: spec),
        throwsA(isA<StateError>()),
      );
      expect(repository.linkFileId, isNull);
    });

    test('uploads with the caller context and spec', () async {
      final repository = _RecordingRepository();

      await UploadDriveFileInteractor(repository).execute(context: context, spec: spec);

      expect(repository.uploadContext, same(context));
      expect(repository.uploadSpec, same(spec));
    });

    test('surfaces the share link failure after a successful upload', () async {
      final repository = _RecordingRepository(linkError: StateError('link failed'));

      await expectLater(
        UploadDriveFileInteractor(repository).execute(context: context, spec: spec),
        throwsA(isA<StateError>()),
      );
      expect(repository.uploadSpec, same(spec));
      expect(repository.linkFileId, equals('file-1'));
    });

    test('does not mint a link when cancelled after the upload succeeded', () async {
      final cancel = Completer<void>();
      final repository = _RecordingRepository(onUploaded: cancel.complete);

      await UploadDriveFileInteractor(repository)
          .execute(context: context, spec: spec, cancelSignal: cancel.future)
          .catchError((_) => DriveSharedFile(name: '', link: Uri()));

      expect(repository.uploadSpec, same(spec));
      expect(repository.linkFileId, isNull);
    });

    test('drops the link when cancelled while it is minted', () async {
      final cancel = Completer<void>();
      final repository = _RecordingRepository(onLinkRequested: cancel.complete);

      await expectCancelled(repository, cancel.future);

      expect(repository.linkFileId, equals('file-1'));
    });

    test('treats a failed cancel signal as a cancel', () async {
      final repository = _RecordingRepository();

      await expectCancelled(repository, Future<void>.error(StateError('signal failed')));

      expect(repository.linkFileId, isNull);
    });
  });
}
