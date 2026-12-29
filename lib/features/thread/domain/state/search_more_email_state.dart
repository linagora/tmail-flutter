import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:model/email/presentation_email.dart';

class SearchingMoreState extends LoadingState {}

class SearchMoreEmailSuccess extends UIState {
  final List<PresentationEmail> emailList;
  final int serverEmailCount;

  SearchMoreEmailSuccess(this.emailList, {int? serverEmailCount})
    : serverEmailCount = serverEmailCount ?? emailList.length;

  @override
  List<Object> get props => [emailList, serverEmailCount];
}

class SearchMoreEmailFailure extends FeatureFailure {

  SearchMoreEmailFailure(dynamic exception) : super(exception: exception);
}