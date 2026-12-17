import 'package:delegation/model/delegated_account.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/delegated_send_mode_listener.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegated_accounts_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_send_as_provider.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/local/local_cache_managers_providers.dart';

import '../../../../fixtures/delegated_to_me_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  final bobMailbox = ActiveAccount.delegated(DelegationFixtures.withSendAs(DelegationFixtures.session()), DelegationFixtures.bobAccountId);
  late FakeDelegatedAccountRepository repository;
  late ProviderContainer container;

  DelegatedAccount bob({required bool sendAs}) =>
      DelegatedAccount(id: Id('bob-delegation'), username: DelegationFixtures.bobAddress, sendAs: sendAs);

  setUp(() async {
    repository = FakeDelegatedAccountRepository();
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    container = ProviderContainer.test(retry: (_, __) => null, overrides: [
      getDelegatedAccountsInteractorProvider.overrideWithValue(GetDelegatedAccountsInteractor(repository)),
      sharedPreferencesProvider.overrideWithValue(preferences),
    ]);
  });

  tearDown(() {
    for (final load in repository.pendingLoads) {
      if (!load.isCompleted) load.complete([]);
    }
  });

  Future<void> openComposer(WidgetTester tester, List<DelegatedSendMode> modes) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: DelegatedSendModeListener(mailbox: bobMailbox, onSendMode: modes.add, child: const SizedBox()),
    ));
  }

  testWidgets(
    'SHOULD read the owner\'s rule again WHEN a composer opens while another widget keeps an old rule alive',
    (tester) async {
      // Stands in for the Viewing banner, which watches the rule for as long as the mailbox is open.
      container.listen(delegatedSendAsProvider(bobMailbox), (_, __) {});
      await tester.pump();
      repository.pendingLoads.single.complete([bob(sendAs: true)]);
      await container.read(delegatedSendAsProvider(bobMailbox).future);

      final modes = <DelegatedSendMode>[];
      await openComposer(tester, modes);
      await tester.pump();
      expect(repository.pendingLoads, hasLength(2));

      repository.pendingLoads.last.complete([bob(sendAs: false)]);
      await container.read(delegatedSendAsProvider(bobMailbox).future);
      await tester.pump();

      expect(modes.map((mode) => mode.right), [DelegateSendRight.choosable, DelegateSendRight.onBehalfOnly]);
    },
  );
}
