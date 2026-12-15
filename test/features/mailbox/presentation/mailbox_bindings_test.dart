import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/mailbox/domain/repository/mailbox_repository.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_cached_mailboxes_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_bindings.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

class _MockMailboxRepository extends Mock implements MailboxRepository {}

void main() {
  const settingsRoute = '/settings';

  setUp(() {
    Get.testMode = true;
    Get.put<MailboxRepository>(_MockMailboxRepository());
    MailboxBindings().bindingsInteractor();
  });

  tearDown(Get.reset);

  testWidgets(
    'GetCachedMailboxesInteractor stays available after the route that first read it is closed',
    (tester) async {
      final readsInSettings = <GetCachedMailboxesInteractor?>[];

      await tester.pumpWidget(GetMaterialApp(
        initialRoute: '/',
        getPages: [
          GetPage(name: '/', page: () => const SizedBox.shrink()),
          GetPage(
            name: settingsRoute,
            page: () => const SizedBox.shrink(),
            binding: BindingsBuilder(() {
              readsInSettings.add(getBinding<GetCachedMailboxesInteractor>());
            }),
          ),
        ],
      ));

      Get.toNamed(settingsRoute);
      await tester.pumpAndSettle();
      Get.back();
      await tester.pumpAndSettle();

      Get.toNamed(settingsRoute);
      await tester.pumpAndSettle();

      expect(readsInSettings, hasLength(2));
      expect(readsInSettings.first, isNotNull);
      expect(readsInSettings.last, isNotNull);
    },
  );
}
