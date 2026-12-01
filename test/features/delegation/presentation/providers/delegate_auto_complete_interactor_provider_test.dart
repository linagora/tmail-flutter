import 'package:contact/contact/model/capability_contact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:dio/dio.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/contact/data/network/contact_api.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    Get.put(ContactAPI(HttpClient(Dio())));
    Get.put(RemoteExceptionThrower());
    container = ProviderContainer();
  });

  tearDown(() {
    container.dispose();
    Get.reset();
  });

  test('should give no interactor when my account has no contact autocomplete', () {
    final session = DelegationFixtures.session();

    expect(container.read(delegateAutoCompleteInteractorProvider(session)), isNull);
  });

  test('should give no interactor when only a delegated account has contact autocomplete', () {
    final session = DelegationFixtures.sessionWithBobCapabilities({tmailContactCapabilityIdentifier});

    expect(container.read(delegateAutoCompleteInteractorProvider(session)), isNull);
  });

  test('should build the interactor from the session capability without any autocomplete binding registered', () {
    final session = DelegationFixtures.sessionWithBobCapabilities(
      const {},
      myExtraCapabilities: {tmailContactCapabilityIdentifier},
    );

    expect(container.read(delegateAutoCompleteInteractorProvider(session)), isA<GetAutoCompleteInteractor>());
  });
}
