import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource_impl/blob_access_datasource_impl.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/unauthenticated_blob_access_api.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/main/exceptions/remote/authentication_exception.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/exception_thrower.dart';

import 'blob_access_datasource_impl_test.mocks.dart';

@GenerateNiceMocks([
  MockSpec<UnauthenticatedBlobAccessApi>(),
  MockSpec<ExceptionThrower>(),
  MockSpec<Session>(),
])
void main() {
  late MockUnauthenticatedBlobAccessApi api;
  late MockExceptionThrower exceptionThrower;
  late MockSession session;
  late BlobAccessDataSourceImpl dataSource;
  final accountId = AccountId(Id('account'));
  final blobId = Id('blob');

  setUp(() {
    api = MockUnauthenticatedBlobAccessApi();
    exceptionThrower = MockExceptionThrower();
    session = MockSession();
    dataSource = BlobAccessDataSourceImpl(api, exceptionThrower);
  });

  group('blob access datasource impl test:', () {
    test('returns the API results unchanged', () async {
      final results = {
        blobId: BlobAccessGranted(Uri.parse('https://jmap.example.com/b'), null),
      };
      when(api.mint(session, accountId, [blobId])).thenAnswer((_) async => results);

      expect(await dataSource.mint(session, accountId, [blobId]), results);
    });

    test('sends a DioException through the ExceptionThrower', () async {
      final dioException = DioException(
        requestOptions: RequestOptions(path: ''),
        response: Response(requestOptions: RequestOptions(path: ''), statusCode: 401),
      );
      when(api.mint(session, accountId, [blobId])).thenThrow(dioException);
      when(exceptionThrower.throwException(dioException, any))
          .thenThrow(const BadCredentialsException());

      await expectLater(
        dataSource.mint(session, accountId, [blobId]),
        throwsA(isA<BadCredentialsException>()),
      );
    });

    test('keeps a BlobAccessTimeout away from the ExceptionThrower', () async {
      when(api.mint(session, accountId, [blobId])).thenThrow(const BlobAccessTimeout());

      await expectLater(
        dataSource.mint(session, accountId, [blobId]),
        throwsA(isA<BlobAccessTimeout>()),
      );
      verifyNever(exceptionThrower.throwException(any, any));
    });
  });
}
