import 'package:get/get.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';

part 'saved_to_drive_keyword_provider.g.dart';

@riverpod
EmailRepository savedToDriveKeywordRepository(Ref ref) => Get.find<EmailRepository>();
