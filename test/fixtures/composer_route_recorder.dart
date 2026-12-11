import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';

/// Stands in for the app navigator and records the account of every composer route GetX pushes.
class ComposerRouteRecorder extends Fake implements NavigatorState {
  final List<AccountId?> openedOn = [];

  /// Routes GetX navigation here until the test ends.
  void install() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final appKey = Get.key;
    final appTestMode = Get.testMode;
    Get.addKey(_RecorderKey(this));
    // Lets GetX navigate without a widget tree.
    Get.testMode = true;
    addTearDown(() {
      Get.addKey(appKey);
      Get.testMode = appTestMode;
    });
  }

  @override
  Future<T?> pushNamed<T extends Object?>(String routeName, {Object? arguments}) {
    openedOn.add((arguments as ComposerArguments).accountId);
    // The composer stays open for the rest of the test.
    return Completer<T?>().future;
  }

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) => 'ComposerRouteRecorder';
}

class _RecorderKey extends LabeledGlobalKey<NavigatorState> {
  _RecorderKey(this._navigator) : super('composer route recorder');

  final NavigatorState _navigator;

  @override
  NavigatorState? get currentState => _navigator;

  // No widget tree: the dashboard opens the phone-sized composer route.
  @override
  BuildContext? get currentContext => null;
}
