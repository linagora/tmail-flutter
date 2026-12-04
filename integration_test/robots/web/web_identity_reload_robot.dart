import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/identity_creator/data/datasource_impl/local_identity_creator_data_source_impl.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/identity_creator_controller.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/identity_creator_view.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/identities_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:universal_html/html.dart' as html;

import '../../base/core_robot.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import '../abstract/abstract_identity_reload_robot.dart';

class WebIdentityReloadRobot extends CoreRobot
    implements AbstractIdentityReloadRobot {
  WebIdentityReloadRobot(PatrolIntegrationTester $) : super($) {
    addTearDown(_removeDraft);
  }

  IdentityCreatorController get _creator =>
      Get.find<IdentityCreatorController>();

  bool get _hasDraft => html.window.sessionStorage.keys.any(
    (key) => key.startsWith(
      LocalIdentityCreatorDataSourceImpl.sessionStorageKeyword,
    ),
  );

  void _removeDraft() => html.window.sessionStorage.removeWhere(
    (key, _) => key.startsWith(
      LocalIdentityCreatorDataSourceImpl.sessionStorageKeyword,
    ),
  );

  /// Neither the tester's text input nor key presses reach the name field in
  /// a web debug run: the browser's editing element owns it and echoes its
  /// empty value back. Unfocus the field first so nothing echoes, then fill it
  /// and notify the controller as the field's onChanged does.
  @override
  Future<void> enterName(String name) async {
    final context = $.tester.element(find.byType(IdentityCreatorView));
    _creator.inputNameIdentityFocusNode.unfocus();
    await $.pumpAndTrySettle();
    _creator.inputNameIdentityController.text = name;
    _creator.updateNameIdentity(context, name);
    await $.pumpAndTrySettle();
    expect(
      _creator.inputNameIdentityController.text,
      name,
      reason: 'The name field should hold "$name" after typing it',
    );
  }

  @override
  Future<void> toggleSetDefault() async {
    await $(AppLocalizations().setDefaultIdentity).tap();
    await $.pumpAndTrySettle();
  }

  @override
  String get selectedEmail => _creator.emailOfIdentity.value?.email ?? '';

  @override
  String? pickAlternativeEmail() {
    final alternative = _creator.listEmailAddressDefault.firstWhereOrNull(
      (address) => address.email != selectedEmail,
    );
    if (alternative == null) return null;
    final context = $.tester.element(find.byType(IdentityCreatorView));
    _creator.updateEmailOfIdentity(context, alternative);
    return alternative.email;
  }

  @override
  void dispatchPageHide() => html.window.dispatchEvent(
    html.PageTransitionEvent('pagehide', {'persisted': false}),
  );

  @override
  Future<void> waitForDraftSaved() => waitForCondition(
    () => _hasDraft,
    timeout: TestTimeouts.long,
    reason: 'The identity draft should be saved on pagehide',
  );

  @override
  void expectDraftSaved() => expect(
    _hasDraft,
    isTrue,
    reason: 'The identity draft should stay saved after closing the creator',
  );

  @override
  void clearSavedDraft() => _removeDraft();

  @override
  Future<void> closeCreatorKeepingDraft() async {
    final context = $.tester.element(find.byType(IdentityCreatorView));
    _creator.closeView(context);
    await expectCreatorClosed();
  }

  @override
  Future<void> expectCreatorClosed() async {
    await $.pumpAndTrySettle();
    expect(
      find.byType(IdentityCreatorView),
      findsNothing,
      reason: 'The identity creator should be closed',
    );
  }

  /// On a real reload the app reads the draft through the same
  /// `_handleIdentityCache` from `ever(accountId)`; `handleReloaded` is the
  /// test's entry point to it.
  @override
  void restoreFromCache() {
    final session = Get.find<ManageAccountDashBoardController>().sessionCurrent;
    Get.find<IdentitiesController>().handleReloaded(session!);
  }

  @override
  Future<void> expectRestoredCreatorVisible() =>
      $.waitUntilVisible($(IdentityCreatorView));

  @override
  Future<void> expectRestoredName(String name) async {
    await waitForCondition(
      () => _creator.inputNameIdentityController.text == name,
      timeout: TestTimeouts.long,
      reason: 'The restored identity creator should fill the name "$name"',
    );
    expect(
      _creator.inputNameIdentityController.text,
      name,
      reason: 'The restored identity creator should hold the name "$name"',
    );
  }

  @override
  Future<void> expectRestoredEmail(String email) async {
    await waitForCondition(
      () => selectedEmail == email,
      timeout: TestTimeouts.long,
      reason:
          'The restored identity creator should select $email, '
          'got "$selectedEmail"',
    );
  }

  @override
  Future<void> waitForFormLoaded() => waitForCondition(
    () => _creator.listEmailAddressOfReplyTo.isNotEmpty,
    timeout: TestTimeouts.long,
    reason: 'The identity creator should have loaded the identities',
  );

  @override
  Future<void> expectRestoredDefault(bool isDefault) async {
    // The identities answer decides the checkbox, so wait until it was handled.
    await waitForFormLoaded();
    expect(
      _creator.isDefaultIdentity.value,
      isDefault,
      reason:
          'The identity creator should show "Set default" '
          '${isDefault ? 'checked' : 'unchecked'}',
    );
  }

  @override
  Future<void> saveIdentity() async {
    await $(#save_identity_button).tap();
    await expectCreatorClosed();
  }

  @override
  Future<void> discardRestoredDraft() async {
    final context = $.tester.element(find.byType(IdentityCreatorView));
    _creator.closeView(context);
    await expectCreatorClosed();
    await waitForCondition(
      () => !_hasDraft,
      reason: 'The identity draft should be removed after discarding it',
    );
  }
}
