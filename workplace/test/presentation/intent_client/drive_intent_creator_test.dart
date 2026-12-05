import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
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

  test('renews the token once after a 403 and retries', () async {
    repository.createErrors.add(_status(403));

    final intent = await creator.create(fakeSession(), url, config);

    expect(intent.intentId, 'i1');
    expect(repository.tokens, ['t0', 't1']);
  });

  test('a second 403 is forbidden', () async {
    repository.createErrors.addAll([_status(403), _status(403)]);

    await expectLater(
      creator.create(fakeSession(), url, config),
      throwsA(isA<WorkplaceIntentForbiddenException>()),
    );
    expect(repository.tokens, hasLength(2));
  });

  test('a renewal failure under the bridge is forbidden', () async {
    repository.createErrors.add(_status(403));
    final session = WorkplaceAccessSession(
      const BearerTokenAccessMode('t0'),
      (_) async => throw WorkplaceIntentForbiddenException(),
    );

    await expectLater(
      creator.create(session, url, config),
      throwsA(isA<WorkplaceIntentForbiddenException>()),
    );
  });

  test('rethrows other errors without renewing', () async {
    repository.createErrors.add(_status(500));
    var renewed = false;
    final session = fakeSession(renewer: (mode) async {
      renewed = true;
      return mode;
    });

    await expectLater(creator.create(session, url, config), throwsA(isA<DioException>()));
    expect(renewed, isFalse);

    repository.createErrors.add(WorkplaceIntentUnsupportedException());
    await expectLater(
      creator.create(session, url, config),
      throwsA(isA<WorkplaceIntentUnsupportedException>()),
    );
  });
}
