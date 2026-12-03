import 'dart:async';


import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';

Future<dynamic> push(String routeName, {dynamic arguments}) async {
  return Get.toNamed(routeName, arguments: arguments);
}

Future<dynamic> pushAndPop(String routeName, {dynamic arguments}) async {
  return Get.offNamed(routeName, arguments: arguments);
}

Future<dynamic> popAndPush(String routeName, {dynamic arguments}) async {
  return Get.offAndToNamed(routeName, arguments: arguments);
}

Future<dynamic> pushAndPopAll(String routeName, {dynamic arguments}) async {
  return Get.offAllNamed(routeName, arguments: arguments);
}

void popBack({dynamic result, bool closeOverlays = false}) {
  Get.back(closeOverlays: closeOverlays, result: result);
}

/// True for a Flutter `showDialog` route too, which Get.isOverlaysOpen misses.
bool get isPopupRouteOpen => Get.routing.route is PopupRoute;

/// System Back on an overlay. A dialog whose PopScope refuses to pop (e.g. Drive
/// MOVE hides its close action) gets the event through maybePop, so its own
/// handler runs and canPop:false keeps it open; anything else is popped.
void popBackOrLetDialogHandleIt() {
  final blocksPop = isPopupRouteOpen &&
      Get.routing.route?.popDisposition == RoutePopDisposition.doNotPop;
  if (blocksPop) {
    unawaited(Get.key.currentState?.maybePop());
  } else {
    popBack();
  }
}

bool canBack(BuildContext context) {
  return Navigator.of(context).canPop();
}

BuildContext? get currentContext => Get.context;

BuildContext? get currentOverlayContext => Get.overlayContext;

T? getBinding<T>({String? tag}) {
  if (Get.isRegistered<T>(tag: tag)) {
    return Get.find<T>(tag: tag);
  } else {
    return null;
  }
}