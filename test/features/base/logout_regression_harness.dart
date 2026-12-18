import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/base/base_controller.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';
import 'package:tmail_ui_user/main/bindings/session_end/session_end_bindings.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

import 'logout_regression_test.mocks.dart';

// The only part of `logout_regression_test.dart` that differs from the version
// run on the code before the session-end registry.

/// The session end needs no widget context; the app container is bound once.
Future<void> clearAllDataFor(BaseController controller, {BuildContext? context}) =>
    controller.clearAllData();

void stubCacheClear(MockCachingManager cachingManager, Future<void> Function() clear) =>
    when(cachingManager.clearAllOrThrow()).thenAnswer((_) => clear());

void bindSessionEnd() => SessionEndBindings(container: appProviderContainer).dependencies();

void unbindSessionEnd() => Get.delete<SessionEndRegistry>(force: true);
