import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';
import 'package:tmail_ui_user/main/bindings/session_end/session_end_bindings.dart';

void main() {
  late SessionEndRegistry registry;

  setUp(() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    SessionEndBindings(container: container).dependencies();
    registry = Get.find<SessionEndRegistry>();
    addTearDown(Get.reset);
  });

  List<String> prepareNamesFor(SessionEndTrigger trigger) => registry.prepareHandlers
      .where((handler) => handler.triggers.contains(trigger))
      .map((handler) => handler.name)
      .toList();

  test('a user sign out prepares everything, composers before the mail cache', () {
    expect(prepareNamesFor(SessionEndTrigger.userSignOut), [
      'revokeOtherTabs',
      'signInEmailLink',
      'webComposers',
      'delegatedSnapshots',
      'mailCache',
    ]);
  });

  test('an account switch keeps the web composers, the sign-in link and the mail cache', () {
    expect(prepareNamesFor(SessionEndTrigger.accountSwitch), [
      'revokeOtherTabs',
      'delegatedSnapshots',
    ]);
  });

  test('teardown clears each piece of session state in its stage', () {
    final stageOf = {
      for (final handler in registry.teardownHandlers) handler.name: handler.stage,
    };

    expect(stageOf, {
      'delegation': SessionTeardownStage.session,
      'activeAccount': SessionTeardownStage.session,
      'oidcUserInfo': SessionTeardownStage.session,
      'linagoraEcosystem': SessionTeardownStage.session,
      'sentry': SessionTeardownStage.observability,
      'credentials': SessionTeardownStage.storage,
      'driveToken': SessionTeardownStage.storage,
      'cache': SessionTeardownStage.storage,
      'language': SessionTeardownStage.storage,
      'webView': SessionTeardownStage.storage,
      'closeHive': SessionTeardownStage.close,
      'attachmentKeyword': SessionTeardownStage.close,
    });
  });

  test('the Drive token is cleared after the OIDC token is dropped', () {
    final names = registry.teardownHandlers.map((handler) => handler.name).toList();

    expect(names.indexOf('driveToken'), greaterThan(names.indexOf('credentials')));
  });
}
