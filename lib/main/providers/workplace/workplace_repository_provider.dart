import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:workplace/data/datasource_impl/workplace_datasource_impl.dart';
import 'package:workplace/data/datasource_impl/workplace_drive_datasource_impl.dart';
import 'package:workplace/data/repository_impl/workplace_repository_impl.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';

part 'workplace_repository_provider.g.dart';

@Riverpod(keepAlive: true)
WorkplaceRepository workplaceRepository(Ref ref) => WorkplaceRepositoryImpl(
      WorkplaceDataSourceImpl(),
      WorkplaceDriveDataSourceImpl(),
    );
