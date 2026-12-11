import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';

import '../../presentation/intent_client/intent_client_fakes.dart';

void main() {
  test('the request text never shows the secret download URL', () {
    final request = fakeUploadRequest();

    for (final text in [request.toString(), WorkplaceUploadIntentConfig(request).toString()]) {
      expect(text, isNot(contains('token=secret')));
      expect(text, isNot(contains(request.url.host)));
    }
    expect(request.toString(), contains(request.reference.id));
  });
}
