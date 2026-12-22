import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

import '../../test_utils/bearer_mode.dart';

final _accessMode = bearerMode('drive-token');

void main() {
  group('WorkplaceClosureCall::', () {
    test('exposes the bridge policy it was given', () {
      for (final policy in BridgePolicy.values) {
        expect(
          WorkplaceClosureCall<void>(policy, (_) async {}).bridgePolicy,
          policy,
        );
      }
    });

    test('returns the body result and forwards the access mode', () async {
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      WorkplaceAccessMode? receivedMode;
      final call = WorkplaceClosureCall<List<Uri>>(BridgePolicy.never, (accessMode) async {
        receivedMode = accessMode;
        return [link];
      });

      expect(await call(_accessMode), [link]);
      expect(receivedMode, same(_accessMode));
    });

    test('rethrows the body failure unchanged', () async {
      final error = StateError('boom');
      final call = WorkplaceClosureCall<void>(BridgePolicy.never, (_) async => throw error);

      await expectLater(call(_accessMode), throwsA(same(error)));
    });
  });
}
