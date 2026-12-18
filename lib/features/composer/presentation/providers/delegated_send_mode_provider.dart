import 'package:core/utils/app_logger.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/utils/writer_address.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_send_as_provider.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/notifier/account_identities_notifier.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/local/local_cache_managers_providers.dart';

part 'delegated_send_mode_provider.g.dart';

/// My remembered choice to send on the owner's behalf from [mailbox], keyed on the two users so a session reload keeps it shared.
SendOnBehalfChoiceProvider sendOnBehalfChoiceOf(ActiveAccount mailbox) => sendOnBehalfChoiceProvider(
      mailbox.session.username.value.toLowerCase(),
      mailbox.ownerEmailAddress.toLowerCase(),
    );

/// Shared by every composer, read through [sendOnBehalfChoiceOf].
@riverpod
class SendOnBehalfChoice extends _$SendOnBehalfChoice {
  static const _keyPrefix = 'send_on_behalf';

  String get _key => '$_keyPrefix:$username:$ownerEmailAddress';

  @override
  bool build(String username, String ownerEmailAddress) =>
      ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  /// Applies at once, and still for this run when the device fails to store it.
  Future<void> toggle() async {
    final isOnBehalf = !state;
    state = isOnBehalf;
    final preferences = ref.read(sharedPreferencesProvider);
    try {
      final isStored = await (isOnBehalf ? preferences.setBool(_key, true) : preferences.remove(_key));
      if (!isStored) logWarning('SendOnBehalfChoice: the device did not store the choice');
    } catch (error, stackTrace) {
      logError('SendOnBehalfChoice: could not store the choice', exception: error, stackTrace: stackTrace);
    }
  }
}

/// How I send from [mailbox]. A read that failed for good keeps me on the owner's behalf: the owner may have ruled out
/// sending as them. While it is retried, the rule stays pending.
@riverpod
DelegatedSendMode delegatedSendMode(Ref ref, ActiveAccount mailbox) {
  final sendAs = ref.watch(delegatedSendAsProvider(mailbox));
  // A retry stays pending even when Riverpod kept the earlier value: the owner may have changed the rule since.
  final right = sendAs.retrying
      ? DelegateSendRight.pending
      : sendAs.hasError
      ? DelegateSendRight.onBehalfOnly
      : sendAs.hasValue
          ? switch (sendAs.value) {
              null => DelegateSendRight.asOwner,
              true => DelegateSendRight.choosable,
              false => DelegateSendRight.onBehalfOnly,
            }
          : DelegateSendRight.pending;
  return DelegatedSendMode(
    right: right,
    isOnBehalfChosen: ref.watch(sendOnBehalfChoiceOf(mailbox)),
    writer: _writer(ref, mailbox),
  );
}

/// The signed-in user, the only `Sender` the server accepts, named after my own identity once loaded.
EmailAddress _writer(Ref ref, ActiveAccount mailbox) {
  final ownIdentities = ref.watch(accountIdentitiesProvider(mailbox.personalAccountId))?.identities ?? const [];
  return writerAddressFor(mailbox.writerEmailAddress, ownIdentities);
}
