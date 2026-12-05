import '../entity/bridge_policy.dart';
import '../entity/workplace_access_mode.dart';
import 'workplace_call.dart';

typedef WorkplaceCallBody<T> = Future<T> Function(WorkplaceAccessMode accessMode);

/// A Workplace call written inline: the caller picks the bridge policy and
/// supplies the body that runs under the resolved access mode.
class WorkplaceClosureCall<T> extends WorkplaceCall<T> {
  @override
  final BridgePolicy bridgePolicy;

  final WorkplaceCallBody<T> _body;

  const WorkplaceClosureCall(this.bridgePolicy, this._body);

  @override
  Future<T> call(WorkplaceAccessMode accessMode) => _body(accessMode);
}
