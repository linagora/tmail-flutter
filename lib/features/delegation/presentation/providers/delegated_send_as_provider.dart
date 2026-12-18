import 'package:collection/collection.dart';
import 'package:core/utils/app_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/get_delegated_accounts_state.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';

part 'delegated_send_as_provider.g.dart';

/// One read and at most two retries, so a server that keeps failing costs three requests per composer, not ten.
Duration? retryDelegatedSendAsRead(int retryCount, Object error) =>
    ProviderContainer.defaultRetry(retryCount, error, maxRetries: 2);

/// Whether the owner of [mailbox] lets me send as them, or null when the server lists no delegation from them.
/// A failed read throws, so the composer falls back to sending on the owner's behalf, and is retried by [retryDelegatedSendAsRead].
@Riverpod(retry: retryDelegatedSendAsRead)
Future<bool?> delegatedSendAs(Ref ref, ActiveAccount mailbox) async {
  final result = await ref.watch(getDelegatedAccountsInteractorProvider).execute(mailbox.session).last;
  final delegatedAccounts = result.fold(
    (failure) {
      logWarning('delegatedSendAs: read failed: ${failure.runtimeType}');
      throw failure;
    },
    (success) => (success as GetDelegatedAccountsSuccess).delegatedAccounts,
  );
  final owner = mailbox.ownerEmailAddress.toLowerCase();
  return delegatedAccounts
      .firstWhereOrNull((delegatedAccount) => delegatedAccount.username.toLowerCase() == owner)
      ?.isSendingAs;
}
