import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/list_recipients_collapsed_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/restricted_distribution_option_builder.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_composer_restricted_distribution_robot.dart';

class ComposerRestrictedDistributionRobot extends CoreRobot
    implements AbstractComposerRestrictedDistributionRobot {
  ComposerRestrictedDistributionRobot(super.$);

  static const _option = Key(UiKeys.composerRestrictedDistributionItem);
  static const _icon = Key(UiKeys.composerRestrictedDistributionIcon);

  @override
  Future<void> openMoreMenu() async {
    await $(const Key(UiKeys.composerMoreButton)).tap();
    await $.pumpAndSettle();
  }

  @override
  Future<void> tapRestrictedDistributionOption() async {
    await $(_option).tap();
    await $.pumpAndSettle();
  }

  @override
  Future<void> expectOptionHidden() async {
    // The option is also hidden while the status loads, so assert only once the account is known to lack the label.
    final container = ProviderScope.containerOf($.tester.element(find.byType(MaterialApp)), listen: false);
    await waitForCondition(
      () => container.read(restrictedDistributionStatusProvider) == RestrictedDistributionStatus.off,
      reason: 'the restricted distribution status to settle',
    );
    // The menu is open once its last item, Save as template, is built.
    await waitForCondition(() => $(const Key(UiKeys.saveTemplatePopupItem)).exists);
    expect($(_option), findsNothing);
  }

  @override
  Future<void> expectIconVisible() =>
      waitForCondition(() => $(_icon).exists, reason: 'the restricted distribution icon');

  @override
  Future<void> expectIconHidden() =>
      waitForCondition(() => !$(_icon).exists, reason: 'no restricted distribution icon');

  @override
  Future<void> expectRestrictionRequired() async {
    await waitForCondition(
      () => find.descendant(
        of: find.byKey(_icon),
        matching: find.byTooltip(AppLocalizations().restrictedDistributionRequiredTooltip),
      ).evaluate().isNotEmpty,
      reason: 'the icon telling the restriction is required',
    );
    // A reply opens with its recipients collapsed, and the To field is built only once expanded.
    // The editor can take its focus after the tap and collapse them again, so the tap is repeated.
    final collapsedRecipients = $(RecipientsCollapsedComposerWidget);
    await waitForCondition(
      () async {
        if (collapsedRecipients.exists) await collapsedRecipients.tap();
        return $(RecipientComposerWidget)
            .which<RecipientComposerWidget>(
              (field) => field.prefix == PrefixEmailAddress.to && !field.canAddRecipients,
            )
            .exists;
      },
      reason: 'a To field that takes no new recipient',
    );
  }

  @override
  Future<void> expectOptionLocked() async {
    await openMoreMenu();
    await waitForCondition(() => $(_option).exists, reason: 'the locked option');
    expect($(const Key(UiKeys.saveTemplatePopupItem)), findsNothing);
    final lockedOption = find.ancestor(of: find.byKey(_option), matching: find.byType(LockedRestrictedDistributionOption));
    expect($.tester.widget<LockedRestrictedDistributionOption>(lockedOption).isLocked, isTrue);
    // The web popup ignores Escape, but a tap outside it, here on the More button, closes it on every platform.
    await $.tester.tapAt($.tester.getCenter(find.byKey(const Key(UiKeys.composerMoreButton))));
    await $.pumpAndSettle();
    await waitForCondition(() => !$(_option).exists, reason: 'the more menu to close');
    await expectRestrictionRequired();
  }
}
