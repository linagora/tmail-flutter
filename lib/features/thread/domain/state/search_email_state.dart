import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:model/email/presentation_email.dart';

class SearchingState extends LoadingState {}

class RefreshingSearchState extends LoadingState {}

class SearchEmailSuccess extends UIState {
  final List<PresentationEmail> emailList;
  final int serverEmailCount;

  SearchEmailSuccess(this.emailList, {int? serverEmailCount})
    : serverEmailCount = serverEmailCount ?? emailList.length;

  @override
  List<Object> get props => [emailList, serverEmailCount];
}

class SearchEmailFailure extends FeatureFailure {

  SearchEmailFailure(dynamic exception, {super.onRetry}) : super(exception: exception);
}