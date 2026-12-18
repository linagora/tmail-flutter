import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource_impl/blob_access_datasource_impl.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/unauthenticated_blob_access_api.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/exception_thrower.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';

SaveToDriveTarget makeSaveTarget(
  ActiveAccount account,
  String blobId, {
  String emailId = 'email-1',
  Map<KeyWordIdentifier, bool>? keywords,
}) =>
    SaveToDriveTarget(
      session: account.session,
      accountId: account.accountId,
      emailId: EmailId(Id(emailId)),
      attachment: Attachment(blobId: Id(blobId), name: '$blobId.pdf'),
      keywords: keywords,
    );

class FakeKeywordEmailRepository extends Fake implements EmailRepository {
  final markedEmailIds = <EmailId>[];
  Object? error;
  Object? nextError;

  @override
  Future<void> addLabelToEmail(
    Session session,
    AccountId accountId,
    EmailId emailId,
    KeyWordIdentifier labelKeyword,
  ) async {
    markedEmailIds.add(emailId);
    final once = nextError;
    nextError = null;
    if (once != null) throw once;
    final failure = error;
    if (failure != null) throw failure;
  }
}

class FakeDriveIntentClient extends Fake implements DriveIntentClient {
  final outcomes = <String, Future<DriveUploadOutcome>>{};
  final requests = <DriveUploadRequest>[];
  DriveIntentCancelSignal? cancelSignal;

  /// Each LOOKUP call takes the next prepared answer.
  final lookupAnswers = <Future<DriveLookupAnswer>>[];
  final lookedUp = <List<DriveAttachmentReference>>[];

  /// Each MOVE records its config; an unset answer cancels it.
  final moveConfigs = <WorkplaceMoveIntentConfig>[];
  Future<DriveMoveOutcome>? moveAnswer;

  @override
  Future<DriveMoveOutcome> move(
    BuildContext context,
    WorkplaceAccessSession session,
    Uri platformUrl,
    WorkplaceMoveIntentConfig config,
  ) {
    moveConfigs.add(config);
    return moveAnswer ?? Future.value(const DriveMoveCancelled());
  }

  List<String> get uploadedBlobIds =>
      requests.map((request) => request.reference.blobId).toList();

  @override
  Future<DriveUploadOutcome> upload(
    WorkplaceAccessSession session,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) {
    requests.add(request);
    cancelSignal = cancel;
    return outcomes[request.reference.blobId]!;
  }

  @override
  Future<DriveLookupAnswer> lookup(
    WorkplaceAccessSession session,
    Uri platformUrl,
    List<DriveAttachmentReference> references, {
    DriveIntentCancelSignal? cancel,
  }) {
    lookedUp.add(references);
    cancelSignal = cancel;
    return lookupAnswers.removeAt(0);
  }
}

class FakeWorkplaceAccessModeRunner extends Fake
    implements WorkplaceAccessModeRunner {
  @override
  Future<T> runSession<T>(
    Uri platformUrl,
    BridgePolicy bridgePolicy,
    WorkplaceSessionBody<T> body,
  ) {
    final session = WorkplaceAccessSession(
      const BridgeAccessMode(),
      (_) async => throw UnsupportedError('The fake session cannot renew'),
    );
    return body(session);
  }
}

class FakeUnauthenticatedBlobAccessApi extends Fake
    implements UnauthenticatedBlobAccessApi {
  final mintedBlobIds = <Id>[];
  final blobUrl = Uri.https('mail.example.com', '/download');
  BlobAccessResult? result;
  Exception? error;

  @override
  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  ) async {
    mintedBlobIds.addAll(blobIds);
    final failure = error;
    if (failure != null) throw failure;
    return {
      for (final id in blobIds) id: result ?? BlobAccessGranted(blobUrl, null),
    };
  }
}

/// Rethrows, as the app's thrower does for errors it does not map.
class PassThroughExceptionThrower implements ExceptionThrower {
  const PassThroughExceptionThrower();

  @override
  Never throwException(dynamic error, dynamic stackTrace) => throw error as Object;
}

/// The blob access data source of the app on top of [api], without the GetX thrower.
Override blobAccessOverride(FakeUnauthenticatedBlobAccessApi api) =>
    blobAccessDataSourceProvider.overrideWithValue(
      BlobAccessDataSourceImpl(api, const PassThroughExceptionThrower()),
    );
