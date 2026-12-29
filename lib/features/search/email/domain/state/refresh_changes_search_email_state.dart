
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:model/email/presentation_email.dart';

class RefreshingChangeSearchEmailState extends UIState {}

class RefreshChangesSearchEmailSuccess extends UIState {
  final List<PresentationEmail> emailList;
  final int serverEmailCount;

  RefreshChangesSearchEmailSuccess(this.emailList, {int? serverEmailCount})
    : serverEmailCount = serverEmailCount ?? emailList.length;

  @override
  List<Object> get props => [emailList, serverEmailCount];
}

class RefreshChangesSearchEmailFailure extends FeatureFailure {

  RefreshChangesSearchEmailFailure(dynamic exception) : super(exception: exception);
}