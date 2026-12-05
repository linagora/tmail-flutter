import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';

const driveOrigin = 'https://drive.example.com';

WorkplaceIntent fakeIntent([String id = 'i1']) => WorkplaceIntent(
      intentId: id,
      intentUrl: Uri.parse('$driveOrigin/intents/$id'),
      client: 'https://mail.example.com',
    );

WorkplaceAccessSession fakeSession({WorkplaceModeRenewer? renewer}) => WorkplaceAccessSession(
      const BearerTokenAccessMode('t0'),
      renewer ?? (_) async => const BearerTokenAccessMode('t1'),
    );

class FakeRepository implements WorkplaceRepository {
  final List<Object> createErrors = [];
  final List<WorkplaceIntentConfig> configs = [];
  final List<String> tokens = [];
  int counter = 0;

  @override
  Future<WorkplaceIntent> createIntent({
    required Uri platformUrl,
    required WorkplaceAccessMode accessMode,
    required WorkplaceIntentConfig config,
  }) async {
    configs.add(config);
    tokens.add((accessMode as BearerTokenAccessMode).accessToken);
    if (createErrors.isNotEmpty) throw createErrors.removeAt(0);
    return fakeIntent('i${++counter}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
