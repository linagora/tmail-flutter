import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/workplace_action_config.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/drive_intent_creator.dart';

import 'intent_client_fakes.dart';

DioException _status(int code) => DioException(
      requestOptions: RequestOptions(path: ''),
      response: Response(statusCode: code, requestOptions: RequestOptions(path: '')),
      type: DioExceptionType.badResponse,
    );

void main() {
  final url = Uri.parse(driveOrigin);
  const config = WorkplacePickIntentConfig(addAsLink: WorkplaceActionConfig(), theme: WorkplaceTheme.light);
  late FakeRepository repository;
  late DriveIntentCreator creator;

  setUp(() {
    repository = FakeRepository();
    creator = DriveIntentCreator(repository);
  });

  test('creates the intent under the given token', () async {
    final intent = await creator.create(fakeMode(), url, config);

    expect(intent.intentId, 'i1');
    expect(repository.tokens, ['t0']);
  });

  test('a 403 is forbidden', () async {
    repository.createErrors.add(_status(403));

    await expectLater(
      creator.create(fakeMode(), url, config),
      throwsA(isA<WorkplaceIntentForbiddenException>()),
    );
    expect(repository.tokens, hasLength(1));
  });

  test('rethrows other errors', () async {
    repository.createErrors.add(_status(500));
    await expectLater(creator.create(fakeMode(), url, config), throwsA(isA<DioException>()));

    repository.createErrors.add(WorkplaceIntentUnsupportedException());
    await expectLater(
      creator.create(fakeMode(), url, config),
      throwsA(isA<WorkplaceIntentUnsupportedException>()),
    );
  });
}
