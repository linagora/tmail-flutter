import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/mdn/mdn.dart';

class SendReceiptToSenderLoading extends UIState {}

class SendReceiptToSenderSuccess extends UIState {

  final MDN mdn;
  final AccountId accountId;

  SendReceiptToSenderSuccess(this.mdn, this.accountId);

  @override
  List<Object?> get props => [mdn, accountId];
}

class SendReceiptToSenderFailure extends FeatureFailure {

  SendReceiptToSenderFailure(dynamic exception) : super(exception: exception);
}