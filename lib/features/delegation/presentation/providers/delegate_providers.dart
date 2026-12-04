import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource/delegate_datasource.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource_impl/delegate_datasource_impl.dart';
import 'package:tmail_ui_user/features/delegation/data/network/delegate_api.dart';
import 'package:tmail_ui_user/features/delegation/data/repository/delegate_repository_impl.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/delegate_repository.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/add_delegates_interactor.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegates_interactor.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/remove_delegate_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_cached_mailboxes_interactor.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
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

/// Null when the server has no contact autocomplete, so the add dialog offers no suggestions.
@riverpod
GetAutoCompleteInteractor? delegateAutoCompleteInteractor(Ref ref) => getBinding<GetAutoCompleteInteractor>();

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
