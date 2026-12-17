import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:tmail_ui_user/features/manage_account/data/network/identity_api.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';

import 'jmap/jmap_test_client.dart';

String describeIdentities(List<Identity>? identities) => identities == null
    ? 'null'
    : '[${identities.map((i) => '${i.name}(${i.id?.id.value},mayDelete=${i.mayDelete})').join(', ')}]';

// debugPrint: app logs do not reach the CI console.
void printIdentityDiag(String message) => debugPrintSynchronously(
      '[IDENTITY DIAG ${DateTime.now().toUtc().toIso8601String()}] $message',
    );

/// The app's shared identity cache for [accountId], or a note when it cannot be read.
String sharedIdentityCache(AccountId? accountId) {
  if (accountId == null) return 'no accountId';
  if (!Get.isRegistered<AccountIdentitiesSource>()) return 'source not registered';
  return describeIdentities(
    Get.find<AccountIdentitiesSource>().cachedOf(accountId),
  );
}

/// What the server holds now, with its Identity state.
Future<String> serverIdentities() async {
  try {
    final client = await JmapTestClient.current();
    final response = await IdentityAPI(client.httpClient)
        .getAllIdentities(client.session, client.accountId);
    return 'state=${response.state?.value} ${describeIdentities(response.identities)}';
  } catch (e) {
    return 'server read failed: $e';
  }
}
