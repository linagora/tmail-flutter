import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_url_mint.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/repository/blob_access_repository.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/state/mint_blob_url_state.dart';

class MintBlobUrlInteractor {
  const MintBlobUrlInteractor(this._repository);

  final BlobAccessRepository _repository;

  /// Refusals, an unsupported server and a timeout are expected answers, so they end as a success.
  Stream<Either<Failure, Success>> execute(
    Session session,
    AccountId accountId,
    Id blobId,
  ) async* {
    try {
      final access = (await _repository.mint(session, accountId, [blobId]))[blobId];
      yield Right(MintBlobUrlSuccess(switch (access) {
        BlobAccessGranted(:final url) => BlobUrlMinted(url),
        BlobAccessRefused(:final error) => BlobUrlRefused(error),
        null => const BlobUrlRefused(BlobAccessDenied(type: 'notReturned')),
      }));
    } on BlobAccessNotSupported {
      yield Right(MintBlobUrlSuccess(const BlobUrlNotSupported()));
    } on BlobAccessDenied catch (reason) {
      yield Right(MintBlobUrlSuccess(BlobUrlRefused(reason)));
    } on BlobAccessTimeout {
      yield Right(MintBlobUrlSuccess(const BlobUrlTimedOut()));
    } catch (error) {
      yield Left(MintBlobUrlFailure(error));
    }
  }
}
