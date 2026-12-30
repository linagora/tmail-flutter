import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/email_selection_action_type.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/app_bar/mobile_app_bar_thread_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

void main() {
  Finder button(EmailSelectionActionType type) =>
      find.byKey(Key('${type.name}${UiKeys.selectedEmailActionButtonSuffix}'));

  Future<void> pumpSelection(WidgetTester tester, PresentationMailbox folder) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [AppLocalizationsDelegate()],
      home: Scaffold(
        body: MobileAppBarThreadWidget(
          responsiveUtils: ResponsiveUtils(),
          imagePaths: ImagePaths(),
          mailboxSelected: folder,
          mapMailboxById: {folder.id: folder},
          listEmailSelected: [PresentationEmail(mailboxIds: {folder.id: true})],
          selectMode: SelectMode.ACTIVE,
          filterOption: FilterMessageOption.all,
          openMailboxAction: () {},
          onCancelSelectionAction: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(button(EmailSelectionActionType.selectAll), findsOneWidget);
  }

  testWidgets('hides Archive in a team folder', (tester) async {
    await pumpSelection(tester, PresentationMailbox(
      MailboxId(Id('team-inbox')),
      parentId: MailboxId(Id('team-root')),
      namespace: Namespace('TeamMailbox[bob-guests@example.com]'),
    ));

    expect(button(EmailSelectionActionType.archiveMessage), findsNothing);
  });

  testWidgets('shows Archive in a personal folder', (tester) async {
    await pumpSelection(tester, PresentationMailbox(MailboxId(Id('inbox'))));

    expect(button(EmailSelectionActionType.archiveMessage), findsOneWidget);
  });
}
