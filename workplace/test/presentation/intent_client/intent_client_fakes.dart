import 'dart:async';
import 'dart:convert';

import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/presentation/intent_client/drive_intent_host.dart';
import 'package:workplace/presentation/model/drive_origin_validator.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';
import 'package:workplace/presentation/router/drive_intent_route.dart';
import 'package:workplace/presentation/router/drive_intent_window_source.dart';

const driveOrigin = 'https://drive.example.com';

WorkplaceIntent fakeIntent([String id = 'i1']) => WorkplaceIntent(
      intentId: id,
      intentUrl: Uri.parse('$driveOrigin/intents/$id'),
      client: 'https://mail.example.com',
    );

DriveAttachmentReference fakeReference([String blob = 'b1']) =>
    DriveAttachmentReference(accountId: 'a', emailId: 'e', blobId: blob);

DriveUploadRequest fakeUploadRequest({int? expectedSize = 10, String blob = 'b1'}) =>
    DriveUploadRequest(
      url: Uri.parse('https://jmap.example.com/dl?token=secret'),
      name: 'a.pdf',
      reference: fakeReference(blob),
      expectedSize: expectedSize,
    );

/// Router with no window listener: tests feed it with [send].
DriveIntentMessageRouter fakeRouter() =>
    DriveIntentMessageRouter(windowSource: _NoWindowSource());

class _NoWindowSource implements DriveIntentWindowSource {
  @override
  void start(DriveIntentWindowHandler handler) {}

  @override
  void stop() {}
}

String message(String type, {String id = 'i1', Map<String, dynamic>? extra}) =>
    jsonEncode({'type': 'intent-$id:$type', ...?extra});

void send(DriveIntentMessageRouter router, String raw, {String origin = driveOrigin}) =>
    router.dispatch(raw, origin, null);

class FakeHost implements DriveIntentHost {
  DriveIntentPageFailureCallback? onPageLoadFailed;
  DriveIntentRendererGoneCallback? onRendererGone;
  final List<Map<String, dynamic>> posted = [];
  int closeCount = 0;
  Object? postError;
  FutureOr<void> Function()? onOpen;
  void Function(Map<String, dynamic> data)? onPost;
  Future<void>? postGate;

  @override
  DriveOriginValidator get originValidator => const WebDriveOriginValidator();

  @override
  Future<void> open(
    Uri href, {
    required DriveIntentPageFailureCallback onPageLoadFailed,
    required DriveIntentRendererGoneCallback onRendererGone,
  }) async {
    this.onPageLoadFailed = onPageLoadFailed;
    this.onRendererGone = onRendererGone;
    await onOpen?.call();
  }

  @override
  Future<void> postData(Map<String, dynamic> data, {required Uri href, String? client}) async {
    if (postError != null) throw postError!;
    posted.add(data);
    onPost?.call(data);
    await postGate;
  }

  @override
  bool ownsMessage(Object? source) => true;

  @override
  Future<void> close() async => closeCount++;
}

WorkplaceAccessSession fakeSession({WorkplaceModeRenewer? renewer}) => WorkplaceAccessSession(
      const BearerTokenAccessMode('t0'),
      renewer ?? (_) async => const BearerTokenAccessMode('t1'),
    );

class FakeRepository implements WorkplaceRepository {
  final List<Object> createErrors = [];
  final List<WorkplaceIntentConfig> configs = [];
  final List<String> tokens = [];
  int counter = 0;

  @override
  Future<WorkplaceIntent> createIntent({
    required Uri platformUrl,
    required WorkplaceAccessMode accessMode,
    required WorkplaceIntentConfig config,
  }) async {
    configs.add(config);
    tokens.add((accessMode as BearerTokenAccessMode).accessToken);
    if (createErrors.isNotEmpty) throw createErrors.removeAt(0);
    return fakeIntent('i${++counter}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
