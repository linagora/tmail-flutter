
import 'package:core/utils/platform_info.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/extensions/presentation_email_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/mailbox/select_mode.dart';
import 'package:tmail_ui_user/features/email/presentation/extensions/email_extension.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/features/thread_detail/domain/model/email_in_thread_detail_info.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/routes/route_utils.dart';

extension ListPresentationEmailExtensions on List<PresentationEmail> {

  List<PresentationEmail> syncPresentationEmail({
    required Map<MailboxId, PresentationMailbox> mapMailboxById,
    PresentationMailbox? selectedMailbox,
    bool isSearchEmailRunning = false,
    SearchQuery? searchQuery,
    Set<EmailId?> selectedEmailIds = const {},
  }) {
    final newEmailList = map((presentationEmail) {
      final routeUri = _generateNavigationRoute(
        currentEmail: presentationEmail,
        selectedMailbox: selectedMailbox,
        isSearchEmailRunning: isSearchEmailRunning,
        searchQuery: searchQuery
      );
      final mailboxContain = presentationEmail.findMailboxContain(mapMailboxById);

      return presentationEmail.syncPresentationEmail(
        mailboxContain: mailboxContain,
        routeWeb: routeUri,
        selectMode: selectedEmailIds.contains(presentationEmail.id) ? SelectMode.ACTIVE : null,
      );
    }).toList();

    return newEmailList;
  }

  Uri? _generateNavigationRoute({
    required PresentationEmail currentEmail,
    PresentationMailbox? selectedMailbox,
    bool isSearchEmailRunning = false,
    SearchQuery? searchQuery,
  }) {
    if (PlatformInfo.isWeb) {
      final route = RouteUtils.createUrlWebLocationBar(
        AppRoutes.dashboard,
        router: RouteUtils.dashboardRouterForMailboxOrSearch(
          isSearchRunning: isSearchEmailRunning,
          emailId: currentEmail.id,
          selectedMailbox: selectedMailbox,
          searchQuery: searchQuery,
        )
      );
      return route;
    } else {
      return null;
    }
  }

  List<EmailInThreadDetailInfo> toEmailsInThreadDetailInfo({
    required MailboxId? sentMailboxId,
    required Set<String>? ownerEmailAddresses,
  }) {
    return map(
      (email) => EmailInThreadDetailInfo(
        emailId: email.id!,
        keywords: email.keywords,
        mailboxIds: email.mailboxIds,
        isValidToDisplay: sentMailboxId == null ||
                ownerEmailAddresses == null ||
                ownerEmailAddresses.isEmpty
            ? true
            : email.toEmail().checkEmailValidForThreadDetailAddresses(
                  sentMailboxId,
                  ownerEmailAddresses,
                ),
      ),
    ).toList();
  }
}