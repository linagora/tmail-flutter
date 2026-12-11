import 'dart:async';

import 'package:core/data/model/source_type/data_source_type.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/utils/app_logger.dart';
import 'package:dartz/dartz.dart' as dartz;
import 'package:flutter/cupertino.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/filter/filter.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/sort/comparator.dart';
import 'package:jmap_dart_client/jmap/core/state.dart' as jmap;
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/mailbox/data/datasource/state_datasource.dart';
import 'package:tmail_ui_user/features/mailbox/data/extensions/state_extension.dart';
import 'package:tmail_ui_user/features/mailbox/data/model/state_type.dart';
import 'package:tmail_ui_user/features/thread/data/datasource/thread_datasource.dart';
import 'package:tmail_ui_user/features/thread/data/model/email_change_response.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/domain/model/email_filter.dart';
import 'package:tmail_ui_user/features/thread/domain/model/email_response.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/domain/model/get_email_request.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_email.dart';
import 'package:tmail_ui_user/features/thread/domain/repository/thread_repository.dart';

class ThreadRepositoryImpl extends ThreadRepository {

  final Map<DataSourceType, ThreadDataSource> mapDataSource;
  final StateDataSource stateDataSource;

  ThreadRepositoryImpl(this.mapDataSource, this.stateDataSource);

  @override
  Stream<EmailsResponse> getAllEmail(
    Session session,
    AccountId accountId,
    {
      UnsignedInt? limit,
      int? position,
      Set<Comparator>? sort,
      EmailFilter? emailFilter,
      Properties? propertiesCreated,
      Properties? propertiesUpdated,
      bool getLatestChanges = true,
    }
  ) async* {
    log('ThreadRepositoryImpl::getAllEmail(): filter = ${emailFilter?.mailboxId}');
    final localEmailResponse = await Future.wait([
      mapDataSource[DataSourceType.local]!.getAllEmailCache(
        accountId,
        session.username,
        inMailboxId: emailFilter?.mailboxId,
        sort: sort,
        limit: limit,
        filterOption: emailFilter?.filterOption),
      stateDataSource.getState(accountId, session.username, StateType.email)
    ]).then((List response) {
      return EmailsResponse(emailList: response.first, state: response.last);
    });

    EmailsResponse? networkEmailResponse;

    if (!localEmailResponse.hasEmails()
        || (localEmailResponse.emailList?.length ?? 0) < ThreadConstants.defaultLimit.value) {
      try {
        networkEmailResponse = await mapDataSource[DataSourceType.network]!.getAllEmail(
          session,
          accountId,
          limit: limit,
          position: position,
          sort: sort,
          filter: emailFilter?.filter,
          properties: propertiesCreated);
      } catch (_) {
        // Offline start: show the cached emails before reporting the failed refresh.
        if (localEmailResponse.hasEmails()) yield localEmailResponse;
        rethrow;
      }
      if (_isApproveFilterOption(emailFilter?.filterOption, networkEmailResponse.emailList)) {
        _getFirstPage(
          session,
          accountId,
          sort: sort,
          limit: limit,
          position: position,
          mailboxId: emailFilter?.mailboxId,
          propertiesCreated: propertiesCreated,
        );
      }
      logTrace(
        'ThreadRepositoryImpl::getAllEmail(): '
        'CachedEmail = ${localEmailResponse.emailList?.length}, '
        'CachedNotFoundEmailIds = ${localEmailResponse.notFoundEmailIds?.length}, '
        'CachedState = ${localEmailResponse.state?.value}, '
        'NetworkEmail = ${networkEmailResponse.emailList?.length}, '
        'NetworkNotFoundEmailIds = ${networkEmailResponse.notFoundEmailIds?.length}, '
        'NetworkState = ${networkEmailResponse.state?.value}, '
        'Limit = ${limit?.value}, '
        'MailboxId = ${emailFilter?.mailboxId?.asString}',
      );
      yield networkEmailResponse;
    } else {
      yield localEmailResponse;
    }

    if (networkEmailResponse != null) {
      await _updateEmailCache(
        accountId,
        session.username,
        newCreated: networkEmailResponse.emailList,
        newDestroyed: networkEmailResponse.notFoundEmailIds,
      );
    }

    if (localEmailResponse.hasState()) {
      log('ThreadRepositoryImpl::getAllEmail(): filter = ${emailFilter?.mailboxId} local has state: ${localEmailResponse.state}');
      if (getLatestChanges) {
        await _synchronizeCacheWithChanges(
          session,
          accountId,
          localEmailResponse.state!,
          propertiesCreated: propertiesCreated,
          propertiesUpdated: propertiesUpdated
        );
      }
    } else {
      if (networkEmailResponse != null) {
        log('ThreadRepositoryImpl::getAllEmail(): filter = ${emailFilter?.mailboxId} no local state -> update from network: ${networkEmailResponse.state}');
        if (networkEmailResponse.state != null) {
          await _updateState(accountId, session.username, networkEmailResponse.state!);
        }
      }
    }

    final newEmailResponse = await Future.wait([
      mapDataSource[DataSourceType.local]!.getAllEmailCache(
        accountId,
        session.username,
        inMailboxId: emailFilter?.mailboxId,
        sort: sort,
        limit: limit,
        filterOption: emailFilter?.filterOption),
      stateDataSource.getState(accountId, session.username, StateType.email)
    ]).then((List response) {
      return EmailsResponse(emailList: response.first, state: response.last);
    });

    logTrace(
      'ThreadRepositoryImpl::getAllEmail(): '
      'DisplayedCachedEmail = ${newEmailResponse.emailList?.length}, '
      'DisplayedNotFoundEmailIds = ${newEmailResponse.notFoundEmailIds?.length}, '
      'DisplayedState = ${newEmailResponse.state?.value}',
    );

    yield newEmailResponse;
  }

  @override
  Stream<EmailsResponse> forceQueryAllEmailsForWeb({
    required Session session,
    required AccountId accountId,
    UnsignedInt? limit,
    int? position,
    Set<Comparator>? sort,
    EmailFilter? emailFilter,
    bool? collapseThreads,
    Properties? propertiesCreated,
  }) async* {
    jmap.State? cachedState;

    // Load cached state
    try {
      cachedState = await stateDataSource.getState(
        accountId,
        session.username,
        StateType.email,
      );
    } catch (_) {
      logWarning(
        'ThreadRepositoryImpl::forceQueryAllEmailsForWeb(): '
        'Failed to load cached email state',
      );
    }

    log(
      'ThreadRepositoryImpl::forceQueryAllEmailsForWeb(): '
      'State cache = ${cachedState?.value}',
    );

    // Query fresh emails from server
    final serverResponse = await mapDataSource[DataSourceType.network]!.getAllEmail(
      session,
      accountId,
      limit: limit,
      position: position,
      sort: sort,
      filter: emailFilter?.filter,
      collapseThreads: collapseThreads,
      properties: propertiesCreated,
    );

    final serverCount = serverResponse.emailList?.length ?? 0;
    final notFoundEmailIds = serverResponse.notFoundEmailIds ?? [];
    final stateResponse = cachedState ?? serverResponse.state;

    logTrace(
      'ThreadRepositoryImpl::forceQueryAllEmailsForWeb(): '
      'collapseThreads = $collapseThreads, '
      'ServerEmailCount = $serverCount, '
      'ServerNotFoundEmailIds = ${notFoundEmailIds.length}, '
      'StateResponse = ${stateResponse?.value}',
    );

    if (serverCount > 0 || notFoundEmailIds.isNotEmpty) {
      await _updateEmailCache(
        accountId,
        session.username,
        newCreated: serverResponse.emailList,
        newDestroyed: serverResponse.notFoundEmailIds,
      );
    }

    // Combine server list + keep existing state
    yield EmailsResponse(
      emailList: serverResponse.emailList,
      state: stateResponse,
    );
  }

  bool _isApproveFilterOption(FilterMessageOption? filterOption, List<Email>? listEmailResponse) {
    return filterOption != FilterMessageOption.all && listEmailResponse!.isNotEmpty;
  }

  Future<EmailsResponse> _getFirstPage(
    Session session,
    AccountId accountId,
    {
      Set<Comparator>? sort,
      UnsignedInt? limit,
      int? position,
      MailboxId? mailboxId,
      Properties? propertiesCreated,
      Filter? filter,
      bool? collapseThreads,
    }
  ) async {
      final networkEmailResponse = await mapDataSource[DataSourceType.network]!.getAllEmail(
        session,
        accountId,
        limit: limit ?? ThreadConstants.defaultLimit,
        position: position,
        sort: sort,
        filter: filter ?? EmailFilterCondition(inMailbox: mailboxId),
        properties: propertiesCreated,
        collapseThreads: collapseThreads,
      );
      await _updateEmailCache(
        accountId,
        session.username,
        newCreated: networkEmailResponse.emailList,
        newDestroyed: networkEmailResponse.notFoundEmailIds,
      );

      return networkEmailResponse;
  }

  @visibleForTesting
  Future<List<Email>?> combineEmailCache({
    List<Email>? emailUpdated,
    Properties? updatedProperties,
    List<Email>? emailCacheList,
  }) =>
      _combineEmailCache(
        emailUpdated: emailUpdated,
        updatedProperties: updatedProperties,
        emailCacheList: emailCacheList,
      );

  Future<List<Email>?> _combineEmailCache({
    List<Email>? emailUpdated,
    Properties? updatedProperties,
    List<Email>? emailCacheList
  }) async {
    if (emailUpdated == null || emailUpdated.isEmpty) return emailUpdated;

    if (updatedProperties == null) return null;

    if (updatedProperties.value.containsAll(ThreadConstants.propertiesDefault.value)) {
      log('ThreadRepositoryImpl::_combineEmailCache(): Update use properties default');
      return emailUpdated;
    }

    final combinedEmails = emailUpdated
        .map((email) => _combineUpdatedWithEmailInCache(email, emailCacheList))
        .where((record) => record.oldEmail != null)
        .map((record) => record.oldEmail!.combineEmail(
          record.updatedEmail,
          updatedProperties,
        ))
        .toList();

    return combinedEmails;
  }

  @visibleForTesting
  ({Email updatedEmail, Email? oldEmail}) combineUpdatedWithEmailInCache(
    Email updatedEmail,
    List<Email>? emailCacheList,
  ) =>
      _combineUpdatedWithEmailInCache(updatedEmail, emailCacheList);

  ({Email updatedEmail, Email? oldEmail}) _combineUpdatedWithEmailInCache(
    Email updatedEmail,
    List<Email>? emailCacheList,
  ) {
    final oldEmail = updatedEmail.id != null
        ? emailCacheList?.findEmailById(updatedEmail.id!)
        : null;
    if (oldEmail != null) {
      log('ThredRepositoryImpl::_combineUpdatedWithEmailInCache(): cache hit for this email -> ${oldEmail.id} - ${oldEmail.subject} - ${oldEmail.keywords} - ${oldEmail.mailboxIds} - new update in $updatedEmail');
    } else {
      log('ThreadRepositoryImpl::_combineUpdatedWithEmailInCache(): cache miss for emailId ${updatedEmail.id}');
    }
    return (oldEmail: oldEmail, updatedEmail: updatedEmail);
  }

  Future<void> _updateEmailCache(
    AccountId accountId,
    UserName userName, {
    List<Email>? newUpdated,
    List<Email>? newCreated,
    List<EmailId>? newDestroyed
  }) async {
    await mapDataSource[DataSourceType.local]!.update(
      accountId,
      userName,
      updated: newUpdated,
      created: newCreated,
      destroyed: newDestroyed);
  }

  Future<void> _updateState(
    AccountId accountId,
    UserName userName,
    jmap.State newState,
  ) async {
    log('ThreadRepositoryImpl::_updateState(): [MAIL] $newState');
    await stateDataSource.saveState(
      accountId,
      userName,
      newState.toStateCache(StateType.email),
    );
  }

  @override
  Stream<EmailsResponse> refreshChanges(
    Session session,
    AccountId accountId,
    jmap.State currentState,
    {
      Set<Comparator>? sort,
      UnsignedInt? limit,
      EmailFilter? emailFilter,
      Properties? propertiesCreated,
      Properties? propertiesUpdated,
      bool? collapseThreads,
    }
  ) async* {
    log('ThreadRepositoryImpl::refreshChanges(): $currentState');
    final emailChangeResponse = await _synchronizeCacheWithChanges(
      session,
      accountId,
      currentState,
      propertiesCreated: propertiesCreated,
      propertiesUpdated: propertiesUpdated
    );

    final newEmailResponse = await Future.wait([
      mapDataSource[DataSourceType.local]!.getAllEmailCache(
        accountId,
        session.username,
        inMailboxId: emailFilter?.mailboxId,
        sort: sort,
        limit: limit,
        filterOption: emailFilter?.filterOption,
      ),
      stateDataSource.getState(accountId, session.username, StateType.email)
    ]).then((List response) {
      return EmailsResponse(emailList: response.first, state: response.last);
    });

    if (!newEmailResponse.hasEmails()
        || (newEmailResponse.emailList?.length ?? 0) < ThreadConstants.defaultLimit.value
        || collapseThreads == true) {
      final networkEmailResponse = await _getFirstPage(
        session,
        accountId,
        sort: sort,
        limit: limit,
        filter: emailFilter?.filter,
        mailboxId: emailFilter?.mailboxId,
        propertiesCreated: propertiesCreated,
        collapseThreads: collapseThreads,
      );
      logTrace(
        'ThreadRepositoryImpl::refreshChanges():'
        'collapseThreads = $collapseThreads, '
        'CountEmailCached = ${newEmailResponse.emailList?.length}, '
        'EmailStateCache = ${newEmailResponse.state?.value}, '
        'InMailboxId = ${emailFilter?.mailboxId?.asString}, '
        'Limit = ${limit?.value.toInt()}, '
        'DefaultLimit = ${ThreadConstants.defaultLimit.value.toInt()}, '
        'CountEmailNetwork = ${networkEmailResponse.emailList?.length}, '
        'EmailStateNetwork = ${networkEmailResponse.state?.value}, ',
      );
      // A stopped drain must not let the list state skip changes not yet applied.
      final isDrainStopped = emailChangeResponse?.hasMoreChanges == true;
      yield networkEmailResponse.copyWith(
        state: isDrainStopped ? newEmailResponse.state : null,
        emailChangeResponse: emailChangeResponse,
      );
    } else {
      logTrace(
        'ThreadRepositoryImpl::refreshChanges():'
        'collapseThreads = $collapseThreads, '
        'CountEmailCached = ${newEmailResponse.emailList?.length}, '
        'EmailStateCache = ${newEmailResponse.state?.value}, '
        'InMailboxId = ${emailFilter?.mailboxId?.asString}, '
        'Limit = ${limit?.value.toInt()}, '
        'DefaultLimit = ${ThreadConstants.defaultLimit.value.toInt()}, ',
      );
      yield newEmailResponse.copyWith(emailChangeResponse: emailChangeResponse);
    }
  }

  @override
  Stream<EmailsResponse> loadMoreEmails(GetEmailRequest emailRequest) async* {
    final response = await _getAllEmailsWithoutLastEmailId(emailRequest);
    if (emailRequest.useCache) {
      await _updateEmailCache(
        emailRequest.accountId,
        emailRequest.session.username,
        newCreated: response.emailList,
        newDestroyed: response.notFoundEmailIds,
      );
    }
    logTrace(
      'ThreadRepositoryImpl::loadMoreEmails(): '
      'collapseThreads = ${emailRequest.collapseThreads},'
      'emailList = ${response.emailList?.length},'
      'notFoundEmailIds = ${response.notFoundEmailIds?.length}, '
      'existNotFoundEmails = ${response.existNotFoundEmails}, '
      'state = ${response.state?.value}',
    );
    yield response;
  }

  Future<EmailsResponse> _getAllEmailsWithoutLastEmailId(GetEmailRequest emailRequest) async {
    final emailResponse = await mapDataSource[DataSourceType.network]!
        .getAllEmail(
          emailRequest.session,
          emailRequest.accountId,
          limit: emailRequest.limit,
          position: emailRequest.position,
          sort: emailRequest.sort,
          filter: emailRequest.filter,
          collapseThreads: emailRequest.collapseThreads,
          properties: emailRequest.properties)
        .then((response) {
          final listEmails = response.emailList;
          final serverEmailCount = listEmails?.length ?? 0;
          if (emailRequest.lastEmailId != null && listEmails?.isNotEmpty == true) {
            listEmails?.removeWhere((email) => email.id == emailRequest.lastEmailId);
          }
          return EmailsResponse(
            emailList: listEmails,
            serverEmailCount: serverEmailCount,
            state: response.state,
            notFoundEmailIds: response.notFoundEmailIds,
          );
        });

    return emailResponse;
  }

  @override
  Future<List<SearchEmail>> searchEmails(
    Session session,
    AccountId accountId,
    {
      UnsignedInt? limit,
      int? position,
      Set<Comparator>? sort,
      Filter? filter,
      bool? collapseThreads,
      Properties? properties
    }
  ) async {
    final searchEmailsResponse = await mapDataSource[DataSourceType.network]!.searchEmails(
      session,
      accountId,
      limit: limit,
      position: position,
      sort: sort,
      filter: filter,
      collapseThreads: collapseThreads,
      properties: properties);

    return searchEmailsResponse.toSearchEmails ?? [];
  }

  @override
  Future<List<EmailId>> emptyTrashFolder(
    Session session, 
    AccountId accountId, 
    MailboxId trashMailboxId,
    int totalEmails,
    StreamController<dartz.Either<Failure, Success>> onProgressController
  ) async {
    final listEmailIdDeleted = await mapDataSource[DataSourceType.network]!.emptyMailboxFolder(
      session,
      accountId,
      trashMailboxId,
      totalEmails,
      onProgressController
    );

    await _updateEmailCache(
      accountId,
      session.username,
      newDestroyed: listEmailIdDeleted);

    return listEmailIdDeleted;
  }

  Future<EmailChangeResponse?> _synchronizeCacheWithChanges(
    Session session,
    AccountId accountId,
    jmap.State currentState,
    {
      Properties? propertiesCreated,
      Properties? propertiesUpdated,
    }
  ) async {
    final localEmailList = await mapDataSource[DataSourceType.local]!.getAllEmailCache(accountId, session.username);

    final emailChangeResponse = await mapDataSource[DataSourceType.network]!.getAllEmailChanges(
      session,
      accountId,
      currentState,
      propertiesCreated: propertiesCreated,
      propertiesUpdated: propertiesUpdated);

    if (emailChangeResponse != null) {
      final newEmailUpdated = await _combineEmailCache(
          emailUpdated: emailChangeResponse.updated,
          updatedProperties: emailChangeResponse.updatedProperties,
          emailCacheList: localEmailList);

      log('ThreadRepositoryImpl::_synchronizeCacheWithChanges(): [Changes]: '
          'created = ${emailChangeResponse.created?.length} - '
          'updated = ${newEmailUpdated?.length} - '
          'destroyed = ${emailChangeResponse.destroyed?.length}');

      await _updateEmailCache(
          accountId,
          session.username,
          newCreated: emailChangeResponse.created,
          newUpdated: newEmailUpdated,
          newDestroyed: emailChangeResponse.destroyed);

      // Resume from the /changes cursor reached; Email/get state may be ahead of applied pages.
      final newState = emailChangeResponse.newStateChanges ?? emailChangeResponse.newStateEmail;
      if (newState != null) {
        await _updateState(accountId, session.username, newState);
      }
    }

    return emailChangeResponse;
  }

  @override
  Future<PresentationEmail> getEmailById(
    Session session,
    AccountId accountId,
    EmailId emailId,
    {Properties? properties}
  ) {
    return mapDataSource[DataSourceType.network]!.getEmailById(session, accountId, emailId, properties: properties);
  }

  @override
  Future<List<EmailId>> emptySpamFolder(
    Session session, 
    AccountId accountId, 
    MailboxId spamMailboxId,
    int totalEmails,
    StreamController<dartz.Either<Failure, Success>> onProgressController
  ) async {
    final listEmailIdDeleted = await mapDataSource[DataSourceType.network]!.emptyMailboxFolder(
      session,
      accountId,
      spamMailboxId,
      totalEmails,
      onProgressController
    );

    await _updateEmailCache(
      accountId,
      session.username,
      newDestroyed: listEmailIdDeleted);

    return listEmailIdDeleted;
  }

  @override
  Future<void> clearEmailCacheAndStateCache() =>
      mapDataSource[DataSourceType.local]!.clearEmailCacheAndStateCache();

  @override
  Stream<EmailsResponse> loadAllEmailInFolderWithoutCache({
    required Session session,
    required AccountId accountId,
    UnsignedInt? limit,
    int? position,
    Set<Comparator>? sort,
    EmailFilter? emailFilter,
    Properties? propertiesCreated,
  }) async* {
    final networkDataSource = mapDataSource[DataSourceType.network]!;
    final emailResponse = await networkDataSource.getAllEmail(
      session,
      accountId,
      limit: limit,
      position: position,
      sort: sort,
      filter: emailFilter?.filter,
      properties: propertiesCreated,
    );
    yield emailResponse;
  }
}