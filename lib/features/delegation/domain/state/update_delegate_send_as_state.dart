import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:delegation/model/delegate.dart';

class UpdatingDelegateSendAs extends LoadingState {}

class UpdateDelegateSendAsSuccess extends UIState {
  /// The list re-read in the same request, null when that read failed.
  final List<Delegate>? delegates;

  UpdateDelegateSendAsSuccess(this.delegates);

  @override
  List<Object?> get props => [delegates];
}

class UpdateDelegateSendAsFailure extends FeatureFailure {
  UpdateDelegateSendAsFailure(Object? exception) : super(exception: exception);
}
