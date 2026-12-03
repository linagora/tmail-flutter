import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/unauthenticated_blob_access_api.dart';

part 'blob_access_providers.g.dart';

@Riverpod(keepAlive: true)
UnauthenticatedBlobAccessApi unauthenticatedBlobAccessApi(Ref ref) =>
    UnauthenticatedBlobAccessApi(Get.find<HttpClient>());
