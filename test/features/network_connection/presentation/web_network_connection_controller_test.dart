import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/web_network_connection_controller.dart';

class _FakeConnectivity extends Fake implements Connectivity {
  final changes = StreamController<ConnectivityResult>.broadcast();

  @override
  Stream<ConnectivityResult> get onConnectivityChanged => changes.stream;
}

void main() {
  late _FakeConnectivity connectivity;
  late NetworkConnectionController controller;
  late List<void> restored;

  setUp(() {
    Get.put(ImagePaths());
    Get.put(AppToast());
    connectivity = _FakeConnectivity();
    controller = NetworkConnectionController(connectivity)..onInit();
    restored = [];
    controller.internetRestored.listen(restored.add);
  });

  tearDown(() async {
    controller.onClose();
    await connectivity.changes.close();
    Get.reset();
  });

  Future<void> changeConnectivity(ConnectivityResult result) async {
    connectivity.changes.add(result);
    await pumpEventQueue();
  }

  test('internetRestored emits when the network comes back', () async {
    await changeConnectivity(ConnectivityResult.none);
    await changeConnectivity(ConnectivityResult.wifi);

    expect(restored, hasLength(1));
  });

  test('internetRestored should not emit when the network is lost', () async {
    await changeConnectivity(ConnectivityResult.none);

    expect(restored, isEmpty);
  });
}
