import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/datasource/workplace_datasource.dart';
import 'package:workplace/data/datasource/workplace_drive_datasource.dart';
import 'package:workplace/data/repository_impl/workplace_repository_impl.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_request_context.dart';

class _UnusedWorkplaceDataSource extends Fake implements WorkplaceDataSource {}

class _DriveDataSource extends Fake implements WorkplaceDriveDataSource {
  WorkplaceRequestContext? receivedContext;

  @override
  Future<bool> hasFlatSubdomains(WorkplaceRequestContext context) async {
    receivedContext = context;
    return true;
  }
}

void main() {
  test('returns the Drive datasource result for the given context', () async {
    final dataSource = _DriveDataSource();
    final repository = WorkplaceRepositoryImpl(_UnusedWorkplaceDataSource(), dataSource);
    final context = WorkplaceRequestContext(
      platformUrl: Uri.parse('https://user.example.com'),
      accessMode: const BridgeAccessMode(),
    );

    expect(await repository.hasFlatSubdomains(context), isTrue);
    expect(dataSource.receivedContext, same(context));
  });
}
