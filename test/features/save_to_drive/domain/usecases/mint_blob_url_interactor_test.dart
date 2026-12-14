import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_url_mint.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/repository/blob_access_repository.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/state/mint_blob_url_state.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/usecases/mint_blob_url_interactor.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _Repository implements BlobAccessRepository {
  _Repository(this._answer);

  final Future<Map<Id, BlobAccessResult>> Function() _answer;

  @override
  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  ) =>
      _answer();
}

void main() {
  final session = DelegationFixtures.session();
  final accountId = session.accountId;
  final blobId = Id('blob-1');

  Future<Either<Failure, Success>> run(
    Future<Map<Id, BlobAccessResult>> Function() answer,
  ) =>
      MintBlobUrlInteractor(_Repository(answer)).execute(session, accountId, blobId).last;

  BlobUrlMint? mintOf(Either<Failure, Success> result) => result.fold(
        (_) => null,
        (success) => success is MintBlobUrlSuccess ? success.mint : null,
      );

  final url = Uri.https('mail.example.com', '/download');

  test('a granted URL ends as minted', () async {
    final result = await run(() async => {blobId: BlobAccessGranted(url, null)});

    expect(mintOf(result), isA<BlobUrlMinted>().having((m) => m.url, 'url', url));
  });

  test('a per-blob refusal keeps its reason', () async {
    final result = await run(
      () async => {blobId: const BlobAccessRefused(BlobAccessDenied(type: 'forbidden'))},
    );

    expect(
      mintOf(result),
      isA<BlobUrlRefused>().having((m) => m.reason.type, 'type', 'forbidden'),
    );
  });

  test('a missing answer ends as a refusal', () async {
    final result = await run(() async => {});

    expect(mintOf(result), isA<BlobUrlRefused>());
  });

  test('BlobAccessDenied ends as a refusal, not a failure', () async {
    final result = await run(() async => throw const BlobAccessDenied(type: 'serverFail'));

    expect(mintOf(result), isA<BlobUrlRefused>());
  });

  test('BlobAccessNotSupported ends as not supported', () async {
    final result = await run(() async => throw const BlobAccessNotSupported());

    expect(mintOf(result), isA<BlobUrlNotSupported>());
  });

  test('BlobAccessTimeout ends as timed out', () async {
    final result = await run(() async => throw const BlobAccessTimeout());

    expect(mintOf(result), isA<BlobUrlTimedOut>());
  });

  test('any other error is a failure carrying the exception', () async {
    final error = StateError('boom');

    final result = await run(() async => throw error);

    expect(
      result,
      isA<Left<Failure, Success>>().having(
        (left) => (left.value as MintBlobUrlFailure).exception,
        'exception',
        error,
      ),
    );
  });
}
