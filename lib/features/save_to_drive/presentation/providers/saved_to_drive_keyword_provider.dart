import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/saved_to_drive_keyword_api.dart';

part 'saved_to_drive_keyword_provider.g.dart';

@Riverpod(keepAlive: true)
SavedToDriveKeywordApi savedToDriveKeywordApi(Ref ref) =>
    SavedToDriveKeywordApi(Get.find<HttpClient>());
