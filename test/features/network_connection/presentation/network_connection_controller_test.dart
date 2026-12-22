import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart';

class _FakeConnectivity extends Fake implements Connectivity {
  @override
  Stream<ConnectivityResult> get onConnectivityChanged => const Stream.empty();
}

class _FakeInternetConnectionChecker extends Fake implements InternetConnectionChecker {
  final statusChanges = StreamController<InternetConnectionStatus>.broadcast();

  @override
  Stream<InternetConnectionStatus> get onStatusChange => statusChanges.stream;
}

void main() {
  late _FakeInternetConnectionChecker checker;
  late NetworkConnectionController controller;
  late List<void> restored;

  setUp(() {
    checker = _FakeInternetConnectionChecker();
    controller = NetworkConnectionController(_FakeConnectivity(), internetConnectionChecker: checker)
      ..onInit();
    restored = [];
    controller.internetRestored.listen(restored.add);
  });

  tearDown(() async {
    controller.onClose();
    await checker.statusChanges.close();
  });

  Future<void> changeStatus(InternetConnectionStatus status) async {
    checker.statusChanges.add(status);
    await pumpEventQueue();
  }

  test('internetRestored emits when the internet comes back', () async {
    await changeStatus(InternetConnectionStatus.disconnected);
    await changeStatus(InternetConnectionStatus.connected);

    expect(restored, hasLength(1));
  });

  test('internetRestored should not emit when the internet is lost', () async {
    await changeStatus(InternetConnectionStatus.connected);
    await changeStatus(InternetConnectionStatus.disconnected);

    expect(restored, hasLength(1));
  });
}
