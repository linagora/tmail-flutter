import 'package:core/utils/app_logger.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/autocomplete/auto_complete_pattern.dart';
import 'package:tmail_ui_user/features/composer/data/repository/auto_complete_repository_impl.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/composer/domain/state/get_autocomplete_state.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource/delegate_datasource.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource_impl/delegate_datasource_impl.dart';
import 'package:tmail_ui_user/features/delegation/data/network/delegate_api.dart';
import 'package:tmail_ui_user/features/delegation/data/repository/delegate_repository_impl.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/delegate_repository.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/add_delegates_interactor.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegates_interactor.dart';
import 'package:tmail_ui_user/features/contact/data/datasource_impl/tmail_contact_datasource_impl.dart';
import 'package:tmail_ui_user/features/contact/data/network/contact_api.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/remove_delegate_interactor.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/update_delegate_send_as_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_cached_mailboxes_interactor.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';

part 'delegate_providers.g.dart';

@riverpod
DelegateApi delegateApi(Ref ref) => DelegateApi(Get.find<HttpClient>());

@riverpod
DelegateDatasource delegateDatasource(Ref ref) => DelegateDatasourceImpl(
      ref.watch(delegateApiProvider),
      Get.find<RemoteExceptionThrower>(),
    );

@riverpod
DelegateRepository delegateRepository(Ref ref) =>
    DelegateRepositoryImpl(ref.watch(delegateDatasourceProvider));

@riverpod
GetDelegatesInteractor getDelegatesInteractor(Ref ref) =>
    GetDelegatesInteractor(ref.watch(delegateRepositoryProvider));

@riverpod
AddDelegatesInteractor addDelegatesInteractor(Ref ref) =>
    AddDelegatesInteractor(ref.watch(delegateRepositoryProvider));

@riverpod
RemoveDelegateInteractor removeDelegateInteractor(Ref ref) =>
    RemoveDelegateInteractor(ref.watch(delegateRepositoryProvider));

@riverpod
UpdateDelegateSendAsInteractor updateDelegateSendAsInteractor(Ref ref) =>
    UpdateDelegateSendAsInteractor(ref.watch(delegateRepositoryProvider));

/// Null when my account has no TMail contact autocomplete, so delegation offers no suggestion and shows
/// addresses. Built here instead of read from GetX, which registers it only once a controller injects it.
@riverpod
GetAutoCompleteInteractor? delegateAutoCompleteInteractor(Ref ref, Session session) {
  if (!session.supportsTMailContactAutocomplete(session.accountId)) return null;
  final datasource = TMailContactDataSourceImpl(Get.find<ContactAPI>(), Get.find<RemoteExceptionThrower>());
  return GetAutoCompleteInteractor(AutoCompleteRepositoryImpl({datasource}));
}

/// Lowercased addresses of the team mailboxes the user is a member of, which cannot be delegates.
/// Read from the mailbox cache so opening the dialog does not rewrite it. Empty when they cannot be read, since the server still refuses them on add.
@riverpod
Future<Set<String>> teamMailboxEmails(Ref ref, Session session) async {
  // shortcut: unregistered after a web reload straight into Settings, so only the server refuses then, use a Riverpod mailbox provider once one exists.
  final interactor = getBinding<GetCachedMailboxesInteractor>();
  if (interactor == null) return {};
  final results = await interactor.execute(session, session.accountId).toList();
  final success = results.last.fold((_) => null, (success) => success);
  if (success is! GetAllMailboxSuccess) return {};
  return success.mailboxList
      .where((mailbox) => mailbox.isTeamMailboxRoot)
      .map((mailbox) => mailbox.emailTeamMailBoxes.toLowerCase())
      .toSet();
}

/// One lookup and at most two retries, so a permanent failure costs three queries per address, not ten.
Duration? retryContactNameLookup(int retryCount, Object error) =>
    ProviderContainer.defaultRetry(retryCount, error, maxRetries: 2);

/// Name of my contact whose address is [emailAddress], or null when none matches, the name is only the
/// address, or my account has no contact autocomplete, so callers keep showing the address.
/// A failed query throws and is retried by [retryContactNameLookup].
@Riverpod(retry: retryContactNameLookup)
Future<String?> contactName(Ref ref, Session session, String emailAddress) async {
  final interactor = ref.watch(delegateAutoCompleteInteractorProvider(session));
  if (interactor == null) return null;
  // The email field is searched as one n-gram term of at most maxGram characters (29 by default), so a whole address
  // longer than that finds nothing: it searches the local part and matches the address below.
  final localPart = emailAddress.split('@').first;
  final result = await interactor.execute(AutoCompletePattern(word: localPart, accountId: session.accountId));
  final contacts = result.fold<List<EmailAddress>>(
    (failure) {
      logWarning('contactName: autocomplete failed: ${failure.runtimeType}');
      // Thrown, not read as "no contact", so Riverpod retries a lookup made while offline.
      throw failure;
    },
    (success) => success is GetAutoCompleteSuccess ? success.listEmailAddress : const [],
  );
  final address = emailAddress.toLowerCase();
  // The server keeps one entry per address and name, so a nameless entry can come before a named one.
  return contacts
      .where((contact) => contact.email?.toLowerCase() == address)
      .map((contact) => contact.name?.trim() ?? '')
      .where((name) => name.isNotEmpty && name.toLowerCase() != address)
      .firstOrNull;
}

/// The contact name of [address] when [contactNameProvider] already loaded it, else [address].
/// Reading an unwatched autoDispose provider would send a query and drop it, so this never starts one.
String loadedContactNameOrAddress(ProviderContainer container, Session session, String address) {
  final contactName = contactNameProvider(session, address);
  return (container.exists(contactName) ? container.read(contactName).value : null) ?? address;
}
