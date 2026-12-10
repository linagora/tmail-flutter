
import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:model/extensions/email_id_extensions.dart';
import 'package:tmail_ui_user/features/caching/utils/caching_constants.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/list_attachments_extension.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/list_email_header_extension.dart';
import 'package:tmail_ui_user/features/email/domain/model/detailed_email.dart';
import 'package:tmail_ui_user/features/offline_mode/model/detailed_email_hive_cache.dart';
import 'package:tmail_ui_user/features/thread/data/extensions/email_address_extension.dart';
import 'package:tmail_ui_user/features/thread/data/extensions/map_keywords_extension.dart';

extension DetailedEmailExtension on DetailedEmail {
  DetailedEmailHiveCache toHiveCache() {
    return DetailedEmailHiveCache(
      emailId: emailId.asString,
      timeSaved: createdTime,
      attachments: attachments?.toHiveCache(),
      headers: headers?.toList().toHiveCache(),
      keywords: keywords?.toMapString(),
      emailContentPath: emailContentPath,
      messageId: messageId?.ids.toList(),
      references: references?.ids.toList(),
      inlineImages: inlineImages?.toHiveCache(),
      sMimeStatusHeader: sMimeStatusHeader?.value != null
        ? {IndividualHeaderIdentifier.sMimeStatusHeader.value: sMimeStatusHeader!.value}
        : null,
      identityHeader: identityHeader?.value != null
        ? {IndividualHeaderIdentifier.identityHeader.value: identityHeader!.value}
        : null,
      sender: sender?.map((address) => address.toEmailAddressHiveCache()).toList(),
    );
  }

  String get newEmailFolderPath => CachingConstants.newEmailsContentFolderName;

  String get openedEmailFolderPath => CachingConstants.openedEmailContentFolderName;

  DetailedEmail fromEmailContentPath(String path) {
    return DetailedEmail(
      emailId: emailId,
      createdTime: createdTime,
      attachments: attachments,
      headers: headers,
      keywords: keywords,
      htmlEmailContent: htmlEmailContent,
      emailContentPath: path,
      messageId: messageId,
      references: references,
      inlineImages: inlineImages,
      sMimeStatusHeader: sMimeStatusHeader,
      identityHeader: identityHeader,
      sender: sender,
    );
  }
}