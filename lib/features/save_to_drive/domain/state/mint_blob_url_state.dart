import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_url_mint.dart';

class MintBlobUrlSuccess extends UIState {
  MintBlobUrlSuccess(this.mint);

  final BlobUrlMint mint;

  @override
  List<Object?> get props => [mint];
}

/// An HTTP or unexpected failure; refusals are a [MintBlobUrlSuccess].
class MintBlobUrlFailure extends FeatureFailure {
  MintBlobUrlFailure(Object? exception) : super(exception: exception);
}
