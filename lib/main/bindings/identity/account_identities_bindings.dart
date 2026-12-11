import 'package:get/get.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/riverpod_account_identities_source.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

class AccountIdentitiesBindings extends Bindings {
  @override
  void dependencies() {
    // The only GetX access to the shared identities (ADR-0092).
    Get.put<AccountIdentitiesSource>(RiverpodAccountIdentitiesSource(appProviderContainer), permanent: true);
  }
}
