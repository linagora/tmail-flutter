import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource/blob_access_datasource.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource_impl/blob_access_datasource_impl.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/unauthenticated_blob_access_api.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/repository/blob_access_repository_impl.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/repository/blob_access_repository.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/usecases/mint_blob_url_interactor.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';

part 'blob_access_providers.g.dart';

@Riverpod(keepAlive: true)
UnauthenticatedBlobAccessApi unauthenticatedBlobAccessApi(Ref ref) =>
    UnauthenticatedBlobAccessApi(Get.find<HttpClient>());

@Riverpod(keepAlive: true)
BlobAccessDataSource blobAccessDataSource(Ref ref) => BlobAccessDataSourceImpl(
      ref.watch(unauthenticatedBlobAccessApiProvider),
      Get.find<RemoteExceptionThrower>(),
    );

@Riverpod(keepAlive: true)
BlobAccessRepository blobAccessRepository(Ref ref) =>
    BlobAccessRepositoryImpl(ref.watch(blobAccessDataSourceProvider));

@Riverpod(keepAlive: true)
MintBlobUrlInteractor mintBlobUrlInteractor(Ref ref) =>
    MintBlobUrlInteractor(ref.watch(blobAccessRepositoryProvider));
