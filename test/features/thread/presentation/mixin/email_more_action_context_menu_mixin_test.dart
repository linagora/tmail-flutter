import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/base/widget/context_menu/context_menu_item_action.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/mixin/label_sub_menu_mixin.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/features/thread/presentation/mixin/email_more_action_context_menu_mixin.dart';

import '../../../../fixtures/widget_fixtures.dart';

class _MoreActionMenuHost with LabelSubMenuMixin, EmailMoreActionContextMenu {}

void main() {
  final drEmail = PresentationEmail(keywords: {KeyWordIdentifier('dr'): true});

  Future<List<EmailActionType>> listedActions(WidgetTester tester, RestrictedDistributionStatus status) async {
    late BuildContext context;
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: ProviderContainer.test(overrides: [
        restrictedDistributionStatusProvider.overrideWithValue(status),
      ]),
      child: Builder(builder: (builderContext) {
        context = builderContext;
        return const SizedBox.shrink();
      }),
    ));
    await tester.pumpAndSettle();

    final listed = <EmailActionType>[];
    await _MoreActionMenuHost().openMoreActionContextMenu(EmailContextMenuParams(
      context: context,
      email: drEmail,
      imagePaths: ImagePaths(),
      isLabelAvailable: false,
      labels: null,
      position: null,
      openBottomSheetContextMenu: ({
        required context,
        required List<ContextMenuItemAction> itemActions,
        required onContextMenuActionClick,
        key,
        useGroupedActions = false,
      }) async {
        listed.addAll(itemActions.map((item) => item.action as EmailActionType));
      },
      openPopupMenu: (_, __, ___) async {},
      onHandleEmailByActionType: (_, __, ___) {},
      onSelectLabelAction: (_, __) {},
      onCreateANewLabelAction: () {},
    ));
    return listed;
  }

  group('EmailMoreActionContextMenu on an email with dr', () {
    testWidgets('should not list edit as new when the account has the dr label', (tester) async {
      final actions = await listedActions(tester, RestrictedDistributionStatus.on);

      expect(actions, contains(EmailActionType.moveToMailbox));
      expect(actions, isNot(contains(EmailActionType.editAsNewEmail)));
    });

    testWidgets('should list edit as new when the account has no dr label', (tester) async {
      final actions = await listedActions(tester, RestrictedDistributionStatus.off);

      expect(actions, contains(EmailActionType.editAsNewEmail));
    });
  });
}
