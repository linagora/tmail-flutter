import 'dart:async';
import 'dart:math';

import 'package:core/presentation/extensions/either_view_state_extension.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart' as jmap;
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/email/domain/exceptions/email_exceptions.dart';
import 'package:tmail_ui_user/features/base/base_controller.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_reader.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_load.dart';
import 'package:tmail_ui_user/features/email/domain/model/mark_read_action.dart';
import 'package:tmail_ui_user/features/email/domain/state/delete_email_permanently_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/delete_multiple_emails_permanently_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/move_to_mailbox_state.dart';
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';
import 'package:tmail_ui_user/features/home/data/exceptions/session_exceptions.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/mark_as_mailbox_read_state.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/action/mailbox_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/extensions/presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/dashboard_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/search_controller.dart' as search;
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/move_emails_to_mailbox_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/open_and_close_composer_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/update_current_emails_flags_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/dashboard_routes.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/email_sort_order_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/search_email_filter.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/notifier/search_view_state_notifier.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart'
  if (dart.library.html) 'package:tmail_ui_user/features/network_connection/presentation/web_network_connection_controller.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/websocket/web_socket_message.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/websocket/web_socket_queue_handler.dart';
import 'package:tmail_ui_user/features/labels/presentation/delegates/add_list_label_to_list_emails_delegate.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/labels/handle_logic_label_extension.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_setting.dart';
import 'package:tmail_ui_user/main/providers/settings/local_settings_notifier.dart';
import 'package:tmail_ui_user/features/thread/data/model/email_change_response.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/features/search/email/presentation/search_email_bindings.dart';
import 'package:tmail_ui_user/features/search/email/presentation/coordinator/get_search_email_layout_owner_registry.dart';
import 'package:tmail_ui_user/features/search/email/presentation/coordinator/search_email_layout_owner_registry.dart';
import 'package:tmail_ui_user/features/search/email/presentation/coordinator/search_layout_coordinator.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/filter_message_option_style_extension.dart';
import 'package:tmail_ui_user/features/thread/domain/model/get_email_request.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/features/thread/domain/state/clean_and_get_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/load_more_emails_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/move_multiple_email_to_mailbox_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/refresh_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/refresh_changes_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/search_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/clean_and_get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/load_more_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/refresh_changes_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/search/email/domain/execution/search_execution_intent.dart';
import 'package:tmail_ui_user/features/search/email/domain/model/search_email_result.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_dispatch_context.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_dispatch_context_extension.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_email_failure_mapper.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_execution_observer.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_executor_service.dart';
import 'package:tmail_ui_user/features/search/email/presentation/providers/search_executor_provider.dart';
import 'package:tmail_ui_user/features/search/email/presentation/notifier/search_email_presentation_notifier.dart';
import 'package:tmail_ui_user/features/search/email/presentation/utils/search_email_presentation_owner_utils.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/handle_email_filter_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/handle_keyboard_shortcut_actions_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/list_presentation_email_extensions.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/refresh_thread_detail_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/mixin/email_action_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/auto_load_more_policy.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/delete_action_type.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/folder_load_more.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/loading_more_status.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/mail_list_shortcut_action_view_event.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/refresh_load_more_policy.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/search_status.dart';
import 'package:tmail_ui_user/main/exceptions/remote/method_level_exception.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/routes/navigation_router.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/main/routes/route_utils.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:universal_html/html.dart' as html;

part 'thread_search_execution_observer.dart';

typedef StartRangeSelection = int;
typedef EndRangeSelection = int;

typedef StillAppliesCheck = bool Function();
typedef BrowserInnerHeightReader = int Function();

class ThreadController extends BaseController
    with EmailActionController, ActiveAccountReader, ShownAccountStateConsumer {

  final networkConnectionController = Get.find<NetworkConnectionController>();

  final GetEmailsInMailboxInteractor _getEmailsInMailboxInteractor;
  final RefreshChangesEmailsInMailboxInteractor _refreshChangesEmailsInMailboxInteractor;
  final LoadMoreEmailsInMailboxInteractor _loadMoreEmailsInMailboxInteractor;
  final GetEmailByIdInteractor _getEmailByIdInteractor;
  final CleanAndGetEmailsInMailboxInteractor cleanAndGetEmailsInMailboxInteractor;
  final SearchEmailLayoutOwnerRegistry _searchEmailLayoutOwnerRegistry;

  final listEmailDrag = <PresentationEmail>[].obs;
  bool rangeSelectionMode = false;
  final openingEmail = RxBool(false);
  final loadingMoreStatus = Rx(LoadingMoreStatus.idle);

  late final _folderLoadMore = FolderLoadMore(
    collapseThreads: () => shouldCollapseThreads,
  );

  bool get canLoadMore => _folderLoadMore.hasMore;

  set canLoadMore(bool value) => _folderLoadMore.hasMore = value;

  void stopLoadMoreUntilNextRead() => _folderLoadMore.stopUntilNextRead();

  ProviderSubscription<SearchStatus>? _searchStateSubscription;
  MailboxId? _currentMemoryMailboxId;
  int _peakEmailCount = 0;
  final ScrollController listEmailController = ScrollController();
  final latestEmailSelectedOrUnselected = Rxn<PresentationEmail>();
  @visibleForTesting
  bool isListEmailScrollViewJumping = false;
  // Bumped each time the list is reloaded or replaced, so a layout check queued for the old list is dropped.
  int _listLoadGeneration = 0;
  @visibleForTesting
  BrowserInnerHeightReader browserInnerHeightReader = () => html.window.innerHeight ?? 0;
  WebSocketQueueHandler? _webSocketQueueHandler;
  jmap.State? _stoppedDrainCursor;
  FocusNode? keyboardFocusNode;
  StreamController<MailListShortcutActionViewEvent>? shortcutActionEventController;
  StreamSubscription<MailListShortcutActionViewEvent>? shortcutActionEventSubscription;

  ProviderSubscription<PreferencesSetting>? _localSettingsSubscription;
  late final ThreadSearchExecutionObserver _searchExecutionObserver =
      ThreadSearchExecutionObserver(this);
  @visibleForTesting
  late final SearchLayoutCoordinator searchLayoutCoordinator =
      _createSearchLayoutCoordinator();

  AccountId? get _accountId => activeAccountId;

  Session? get _session => mailboxDashBoardController.sessionCurrent;

  PresentationMailbox? get selectedMailbox => mailboxDashBoardController.selectedMailbox.value;

  MailboxId? get selectedMailboxId => selectedMailbox?.id;

  search.SearchController get searchController => mailboxDashBoardController.searchController;

  SearchEmailFilter get _searchEmailFilter => searchController.committedSearchFilter;

  bool get canSearchMore =>
      appProviderContainer.read(searchEmailPresentationProvider).canSearchMore;

  bool get _isCollapseThreadsEnabled =>
      appProviderContainer.read(localSettingsProvider).threadConfig.isEnabled;

  bool get shouldCollapseThreads => forceEmailQuery && _isCollapseThreadsEnabled;

  SearchQuery? get searchQuery => _searchEmailFilter.text;

  ThreadController(
    this._getEmailsInMailboxInteractor,
    this._refreshChangesEmailsInMailboxInteractor,
    this._loadMoreEmailsInMailboxInteractor,
    this._getEmailByIdInteractor,
    this.cleanAndGetEmailsInMailboxInteractor, {
    SearchEmailLayoutOwnerRegistry searchEmailLayoutOwnerRegistry =
        const GetSearchEmailLayoutOwnerRegistry(),
  }) : _searchEmailLayoutOwnerRegistry = searchEmailLayoutOwnerRegistry;

  // Lazy so dispatch works before onInit, like the old late-final executor.
  SearchExecutorService get _searchService =>
      appProviderContainer.read(searchExecutorServiceProvider);

  SearchDispatchContext? get _dispatchContext =>
      mailboxDashBoardController.buildSearchDispatchContext(
        collapseThreads: _isCollapseThreadsEnabled,
      );

  bool get _isSearchEngaged =>
      appProviderContainer.read(searchViewStateProvider).isSearchEngaged ||
      searchController.isSearchEmailRunning;

  @override
  void onInit() {
    _registerObxStreamListener();
    if (PlatformInfo.isWeb) {
      searchLayoutCoordinator.start();
      onKeyboardShortcutInit();
    }
    _initWebSocketQueueHandler();
    // Web shows search results in this list; mobile uses SearchEmailController.
    if (PlatformInfo.isWeb) _searchService.register(_searchExecutionObserver);
    super.onInit();
  }

  @override
  void onReady() {
    consumeState(Stream.value(Right(GetAllEmailLoading())));
    super.onReady();
  }

  @override
  void onClose() {
    _currentMemoryMailboxId = null;
    listEmailController.dispose();
    if (PlatformInfo.isWeb) {
      searchLayoutCoordinator.dispose();
      onKeyboardShortcutDispose();
    }
    _webSocketQueueHandler?.dispose();
    _localSettingsSubscription?.close();
    _searchStateSubscription?.close();
    if (PlatformInfo.isWeb) {
      _searchService.unregister(_searchExecutionObserver);
    }
    super.onClose();
  }

  @override
  void handleSuccessViewState(Success success) {
    super.handleSuccessViewState(success);
    if (success is GetAllEmailSuccess) {
      _getAllEmailSuccess(success);
    } else if (success is LoadMoreEmailsSuccess) {
      _loadMoreEmailsSuccess(success);
    } else if (success is LoadingMoreEmails) {
      loadingMoreStatus.value = LoadingMoreStatus.running;
    } else if (success is GetEmailByIdLoading) {
      openingEmail.value = true;
    } else if (success is GetEmailByIdSuccess) {
      openingEmail.value = false;
      if (isSearchActive) {
        _openEmailSearchedFromLocationBar(
          email: success.email,
          searchQuery: searchQuery
        );
      } else {
        if (success.mailboxContain != null) {
          _openEmailInsideMailboxFromLocationBar(success.email, success.mailboxContain!);
        } else {
          _openEmailWithoutMailboxFromLocationBar(success.email);
        }
      }
    }
  }

  @override
  void handleFailureViewState(Failure failure) {
    super.handleFailureViewState(failure);
    if (failure is LoadMoreEmailsFailure) {
      _folderLoadMore.pageFailed();
      _syncLoadMoreStatus();
    } else if (failure is GetEmailByIdFailure) {
      openingEmail.value = false;
      _openMissingEmailFromLocationBar(failure);
    } else if (failure is GetAllEmailFailure || failure is CleanAndGetAllEmailFailure) {
      mailboxDashBoardController.updateRefreshAllEmailState(Left(RefreshAllEmailFailure()));
    }
  }

  @override
  void handleErrorViewState(Object error, StackTrace stackTrace) {
    super.handleErrorViewState(error, stackTrace);
    logWarning('ThreadController::handleErrorViewState(): error: $error | stackTrace: $stackTrace');
    _resetLoadingMore();
    _handleErrorGetAllOrRefreshChangesEmail(error, stackTrace);
  }

  @override
  void handleUrgentException({Failure? failure, Exception? exception}) {
    _resetLoadingMore();
    clearState();
    super.handleUrgentException(failure: failure, exception: exception);
  }

  @override
  void onDone() {
    viewState.value.fold(
      (failure) {
        if (failure is GetAllEmailFailure ||
            failure is CleanAndGetAllEmailFailure) {
          _handleOnDoneGetAllEmailFailure();
        }
      },
      (success) {
        if (success is GetAllEmailSuccess) {
          _handleOnDoneGetAllEmailSuccess(success);
        }
      },
    );
  }

  void _initWebSocketQueueHandler() {
    _webSocketQueueHandler = WebSocketQueueHandler(
      processMessageCallback: _handleWebSocketMessage,
      onErrorCallback: onError,
    );
  }

  void _resetLoadingMore() {
    _folderLoadMore.abort();
    if (loadingMoreStatus.value == LoadingMoreStatus.running) {
      loadingMoreStatus.value = LoadingMoreStatus.idle;
    }
  }

  void _registerObxStreamListener() {
    ever(mailboxDashBoardController.selectedMailbox, (mailbox) {
      log('ThreadController::_registerObxStreamListener:SelectedMailbox: ${mailbox?.id} - ${mailbox?.name} | CurrentMemoryMailboxId: $_currentMemoryMailboxId');
      if (mailbox is PresentationMailbox
          && mailbox.mailboxId != _currentMemoryMailboxId) {
        _currentMemoryMailboxId = mailbox.id;
        consumeState(Stream.value(Right(GetAllEmailLoading())));
        resetToOriginalValue();
        getAllEmailAction(
          getLatestChanges: mailboxDashBoardController.isFirstSessionLoad,
          forceEmailQuery: forceEmailQuery,
        );
        mailboxDashBoardController.setIsFirstSessionLoad(false);
      } else if (mailbox == null) { // disable current mailbox when search active
        _currentMemoryMailboxId = null;
        resetToOriginalValue();
      }
    });

    _searchStateSubscription = appProviderContainer.listen(
      searchViewStateProvider.select((state) => state.searchState.searchStatus),
      (previous, next) {
        // Only clear the selection on the transition into active search, so a
        // later state change that stays ACTIVE cannot wipe a fresh selection.
        if (previous != SearchStatus.ACTIVE && next == SearchStatus.ACTIVE) {
          cancelSelectEmail();
        }
      },
    );

    ever(mailboxDashBoardController.dashBoardAction, (action) {
      if (action is SelectionAllEmailAction) {
        setSelectAllEmailAction();
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is CancelSelectionAllEmailAction) {
        cancelSelectEmail();
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is FilterMessageAction) {
        filterMessagesAction(action.option);
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is HandleEmailActionTypeAction) {
        pressEmailSelectionAction(action.emailAction, action.listEmailSelected);
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is OpenEmailDetailedFromSuggestionQuickSearchAction) {
        final mailboxContain = action.presentationEmail.findMailboxContain(mailboxDashBoardController.mapMailboxById);
        final newEmail = generateEmailByPlatform(action.presentationEmail);
        handleEmailActionType(
          EmailActionType.preview,
          newEmail,
          mailboxContain,
        );
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is StartSearchEmailAction
          || action is ClearAdvancedSearchFilterEmailAction) {
        cancelSelectEmail();
        _replaceBrowserHistory();
        _searchEmail();
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is EmptyTrashAction && currentContext != null) {
        deleteSelectionEmailsPermanently(currentContext!, DeleteActionType.all);
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is OpenEmailInsideMailboxFromLocationBar) {
        _getEmailByIdFromLocationBar(
          action.emailId,
          mailboxContain: action.presentationMailbox,
        );
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is OpenEmailWithoutMailboxFromLocationBar) {
        _getEmailByIdFromLocationBar(action.emailId);
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is OpenEmailSearchedFromLocationBar) {
        _handleOpenEmailSearchedFromLocationBar(
          emailId: action.emailId,
          searchQuery: action.searchQuery
        );
      } else if (action is SearchEmailFromLocationBar) {
        _handleSearchEmailFromLocationBar(action.searchQuery);
      } else if (action is SelectDateRangeToAdvancedSearch) {
        if (listEmailController.hasClients) {
          listEmailController.jumpTo(0);
        }
        appProviderContainer
            .read(searchEmailPresentationProvider.notifier)
            .resetSearchMore();
        mailboxDashBoardController.emailsInCurrentMailbox.clear();
      } else if (action is ReclaimMailListKeyboardShortcutFocusAction) {
        refocusMailShortcutFocus();
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is ClearMailListKeyboardShortcutFocusAction) {
        clearMailShortcutFocus();
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is DropPendingMailListShortcutsAction) {
        dropPendingShortcutActions();
        mailboxDashBoardController.clearDashBoardAction();
      } else if (action is RestoreMailboxEmailListAfterSearchAction) {
        restoreMailboxEmailListAfterSearch(force: action.force);
        mailboxDashBoardController.clearDashBoardAction();
      }
    });

    ever(mailboxDashBoardController.emailUIAction, (action) {
      if (action is RefreshChangeEmailAction) {
        _refreshEmailChanges(newState: action.newState);
      } else if (action is RefreshAllEmailAction) {
        refreshAllEmail(shouldClearCache: PlatformInfo.isWeb);
        mailboxDashBoardController.clearEmailUIAction();
      }
    });

    ever(mailboxDashBoardController.viewState, (viewState) {
      if (isSearchActive) return;
      final reactionState = viewState.getOrElse(() => UIState.idle);
      if (reactionState is MarkAsMailboxReadAllSuccess) {
        _handleMarkEmailsAsReadByMailboxId(reactionState.mailboxId);
      } else if (reactionState is MarkAsMailboxReadHasSomeEmailFailure) {
        mailboxDashBoardController.updateEmailFlagByEmailIds(
          reactionState.successEmailIds,
          readAction: ReadActions.markAsRead,
        );
      } else if (reactionState is MoveToMailboxSuccess) {
        mailboxDashBoardController.handleMoveEmailsToMailbox(
          originalMailboxIdsWithEmailIds: reactionState.originalMailboxIdsWithEmailIds,
          destinationMailboxId: reactionState.destinationMailboxId,
        );
        _checkIfCurrentMailboxCanLoadMore();
      } else if (reactionState is MoveMultipleEmailToMailboxAllSuccess) {
        mailboxDashBoardController.handleMoveEmailsToMailbox(
          originalMailboxIdsWithEmailIds: reactionState.originalMailboxIdsWithEmailIds,
          destinationMailboxId: reactionState.destinationMailboxId,
        );
        _checkIfCurrentMailboxCanLoadMore();
      } else if (reactionState is MoveMultipleEmailToMailboxHasSomeEmailFailure) {
        mailboxDashBoardController.handleMoveEmailsToMailbox(
          originalMailboxIdsWithEmailIds: reactionState.originalMailboxIdsWithMoveSucceededEmailIds,
          destinationMailboxId: reactionState.destinationMailboxId,
        );
        _checkIfCurrentMailboxCanLoadMore();
      } else if (reactionState is DeleteEmailPermanentlySuccess) {
        _handleDeleteEmailsPermanentlyFromMailboxId(
          reactionState.mailboxId,
          deletedEmailsCount: 1,
        );
        _checkIfCurrentMailboxCanLoadMore();
      } else if (reactionState is DeleteMultipleEmailsPermanentlyAllSuccess) {
        _handleDeleteEmailsPermanentlyFromMailboxId(
          reactionState.mailboxId,
          deletedEmailsCount: reactionState.emailIds.length,
        );
        _checkIfCurrentMailboxCanLoadMore();
      } else if (reactionState is DeleteMultipleEmailsPermanentlyHasSomeEmailFailure) {
        _handleDeleteEmailsPermanentlyFromMailboxId(
          reactionState.mailboxId,
          deletedEmailsCount: reactionState.emailIds.length,
        );
        _checkIfCurrentMailboxCanLoadMore();
      }
    });

    ever(mailboxDashBoardController.emailsInCurrentMailbox, (emails) {
      final countEmails = emails.length;
      logTrace(
        'ThreadController::Ever(mailboxDashBoardController.emailsInCurrentMailbox): '
        'Count emails is $countEmails, '
        '_peakEmailCount is $_peakEmailCount',
      );
      if (emails.isEmpty) {
        _peakEmailCount = 0;
      } else if (countEmails > _peakEmailCount) {
        _peakEmailCount = countEmails;
      }
    });

    _registerLocalSettingsListener();
  }

  void _registerLocalSettingsListener() {
    if (_localSettingsSubscription != null) return;
    _localSettingsSubscription = appProviderContainer.listen(
      localSettingsProvider,
      (previous, next) {
        if (previous?.threadConfig == next.threadConfig) return;
        if (searchController.isSearchEmailRunning) {
          _searchEmail(refresh: true);
        } else if (forceEmailQuery) {
          getAllEmailAction(
            forceEmailQuery: forceEmailQuery,
          );
        }
      },
      fireImmediately: false,
    );
  }

  void _handleMarkEmailsAsReadByMailboxId(MailboxId mailboxId) {
    if (mailboxDashBoardController.selectedMailbox.value?.id != mailboxId) return;

    for (var presentationEmail in mailboxDashBoardController.emailsInCurrentMailbox) {
      if (presentationEmail.mailboxContain?.id != mailboxId) continue;

      presentationEmail.keywords?[KeyWordIdentifier.emailSeen] = true;
    }
    mailboxDashBoardController.emailsInCurrentMailbox.refresh();
  }

  void _handleDeleteEmailsPermanentlyFromMailboxId(
    MailboxId? mailboxId, {
    required int deletedEmailsCount,
  }) {
    if (mailboxDashBoardController.selectedMailbox.value?.id != mailboxId) return;
    final currentMailbox = mailboxDashBoardController.selectedMailbox.value;
    final currentTotalEmails = currentMailbox?.totalEmails;
    if (currentMailbox != null && currentTotalEmails != null) {
      int newTotalEmails = currentTotalEmails.value.value.toInt() - deletedEmailsCount;
      if (newTotalEmails < 0) newTotalEmails = 0;
      mailboxDashBoardController.selectedMailbox.value = currentMailbox.copyWith(
        totalEmails: TotalEmails(UnsignedInt(newTotalEmails)),
      );
    }
  }

  void _checkIfCurrentMailboxCanLoadMore() {
    final currentMailbox = mailboxDashBoardController.selectedMailbox.value;
    if (currentMailbox == null) return;

    final totalEmailsCount = currentMailbox.countTotalEmails;
    if (totalEmailsCount == 0
      || mailboxDashBoardController.emailsInCurrentMailbox.isNotEmpty
    ) {
      return;
    }

    dispatchState(Right(GetAllEmailLoading()));
  }

  SearchLayoutCoordinator _createSearchLayoutCoordinator() {
    return SearchLayoutCoordinator(
      responsiveUtils: responsiveUtils,
      searchService: _searchService,
      isSearchEngaged: () => _isSearchEngaged,
      isEmailOpened: () => mailboxDashBoardController.isEmailOpened,
      prepareDesktopSearchHandoff: () =>
          _searchExecutionObserver.onNewSearchStarted(),
      activateMobileSearch: () => searchController.activateSimpleSearch(),
      dispatchRoute: mailboxDashBoardController.dispatchRoute,
      isClosed: () => isClosed,
      mobileOwnerRegistry: _searchEmailLayoutOwnerRegistry,
      onBrowserResize: handleBrowserResize,
    );
  }

  // A resize can hand search results to the mobile layout, which then pages them itself.
  @visibleForTesting
  void handleBrowserResize() => _autoLoadMoreAfterLayout(
        stillApplies: () => !isSearchActive || _searchExecutionObserver._ownsSearchResults,
      );

  // The list extent is only up to date once the frame that renders the new rows
  // or the new viewport is laid out, so the decision waits for it.
  void _autoLoadMoreAfterLayout({
    StillAppliesCheck? stillApplies,
    VoidCallback? onLoadMoreNotNeeded,
  }) {
    final mailboxId = selectedMailboxId;
    final listLoad = _listLoadGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed || mailboxId != selectedMailboxId) return;
      if (listLoad != _listLoadGeneration) return;
      if (stillApplies?.call() == false) return;
      if (loadingMoreStatus.value.isRunning) return;
      if (_isAutoLoadMore) {
        _performAutomaticallyLoadMoreEmails();
      } else {
        onLoadMoreNotNeeded?.call();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get _isAutoLoadMore {
    if (listEmailController.hasClients || !PlatformInfo.isWeb) {
      return _isAutoLoadMoreByScrollExtent;
    }
    final browserInnerHeight = browserInnerHeightReader();
    final currentListEmails = mailboxDashBoardController.emailsInCurrentMailbox;
    final totalHeightListEmails = currentListEmails.isEmpty
        ? 0
        : currentListEmails.length *
            ThreadConstants.defaultMaxHeightEmailItemOnBrowser;
    final isAutoLoadMore = AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(
      totalHeightListEmails,
      browserInnerHeight,
    );
    logTrace(
      'ThreadController::_isAutoLoadMore():'
      'BrowserInnerHeight = $browserInnerHeight, '
      'TotalHeightListEmails = $totalHeightListEmails, '
      'ThreadConstants.defaultMaxHeightEmailItemOnBrowser = ${ThreadConstants.defaultMaxHeightEmailItemOnBrowser}, '
      'CountCurrentListEmails = ${currentListEmails.length}, '
      'CanLoadMore = $canLoadMore, '
      'isAutoLoadMore = $isAutoLoadMore ',
    );
    return isAutoLoadMore;
  }

  bool get _isAutoLoadMoreByScrollExtent {
    if (!listEmailController.hasClients) {
      logTrace(
        'ThreadController::_isAutoLoadMoreByScrollExtent(): listEmailController.hasClients = false',
      );
      return false;
    }

    final maxScroll = listEmailController.position.maxScrollExtent;
    final viewport = listEmailController.position.viewportDimension;
    final isAutoLoadMore = AutoLoadMorePolicy.shouldAutoLoadMoreByScrollExtent(maxScroll);

    logTrace(
      'ThreadController::_isAutoLoadMoreByScrollExtent():'
      'maxScroll = $maxScroll, '
      'viewport = $viewport, '
      'CanLoadMore = $canLoadMore, '
      'isAutoLoadMore = $isAutoLoadMore ',
    );

    return isAutoLoadMore;
  }

  void _performAutomaticallyLoadMoreEmails() {
    log('ThreadController::_performAutomaticallyLoadMoreEmails:');
    handleLoadMoreEmailsRequest();
  }

  bool get forceEmailQuery {
    if (!PlatformInfo.isWeb) return false;
    try {
      return AppConfig.isForceEmailQueryEnabled;
    } catch (_) {
      return false;
    }
  }

  void _handleErrorGetAllOrRefreshChangesEmail(Object error, StackTrace stackTrace) async {
    logWarning('ThreadController::_handleErrorGetAllOrRefreshChangesEmail():Error: $error', webConsoleEnabled: true);
    if (error is CannotCalculateChangesMethodResponseException) {
      await _reloadFromClearedEmailCache();
    } else if (error is MethodLevelErrors) {
      if (currentOverlayContext != null && error.message != null) {
        appToast.showToastErrorMessage(
          currentOverlayContext!,
          error.message?.toString() ?? ''
        );
      }
      clearState();
    } else {
      logError(
        'ThreadController::_handleErrorGetAllOrRefreshChangesEmail():Error: $error',
        exception: error,
        stackTrace: stackTrace
      );
      clearState();
      if (currentOverlayContext != null && currentContext != null) {
        appToast.showToastErrorMessage(
          currentOverlayContext!,
          AppLocalizations.of(currentContext!).unknownError,
        );
      }
    }
  }

  // A web search owns the list; elsewhere the mailbox list reloads.
  Future<void> _reloadFromClearedEmailCache() async {
    if (_webSearchOwnsList) {
      await refreshAllEmail(shouldClearCache: true);
      // Search never sets a state; the stale one would fail and clear again on each push.
      mailboxDashBoardController.setCurrentEmailState(null);
      return;
    }
    await cachingManager.clearAllEmailAndStateCache();
    getAllEmailAction(forceEmailQuery: forceEmailQuery);
  }

  void resetToOriginalValue() {
    log('ThreadController::resetToOriginalValue');
    mailboxDashBoardController.emailsInCurrentMailbox.clear();
    mailboxDashBoardController.listEmailSelected.clear();
    mailboxDashBoardController.currentSelectMode.value = SelectMode.INACTIVE;
    _listLoadGeneration++;
    _folderLoadMore.resetList();
    canLoadMore = true;
    appProviderContainer
        .read(searchEmailPresentationProvider.notifier)
        .resetSearchMore();
    _syncLoadMoreStatus();
    // An email still opening for the folder left, or the account left, would hide the list forever.
    openingEmail.value = false;
  }

  @visibleForTesting
  void restoreMailboxEmailListAfterSearch({bool force = false}) {
    if (!searchLayoutCoordinator.takeDesktopSearchPresentation(force: force)) {
      return;
    }
    resetToOriginalValue();
    consumeState(Stream.value(Right(GetAllEmailLoading())));
    getAllEmailAction(
      getLatestChanges: false,
      forceEmailQuery: forceEmailQuery,
    );
  }

  void _getAllEmailSuccess(
    GetAllEmailSuccess success, {
    bool shouldJumpToFirstEmail = true,
  }) {
    log('ThreadController::_getAllEmailSuccess: GetAllForMailboxId = ${success.currentMailboxId?.asString} | SELECTED_MAILBOX_ID = ${selectedMailboxId?.asString} | SELECTED_MAILBOX_NAME = ${selectedMailbox?.name?.name}');
    mailboxDashBoardController.updateRefreshAllEmailState(Right(RefreshAllEmailSuccess()));
    final currentMailboxId = success.currentMailboxId;

    if (currentMailboxId != null) {
      if (selectedMailbox?.isVirtualFolder == true) return;
      if (currentMailboxId != selectedMailboxId) return;
    }
    mailboxDashBoardController.setCurrentEmailState(success.currentEmailState);
    // A reload landing after the user selected must not silently drop the selection.
    final selectedEmailIds = mailboxDashBoardController.isSelectionEnabled()
      ? listEmailSelected.map((email) => email.id).toSet()
      : <EmailId?>{};
    final newListEmail = success.emailList.syncPresentationEmail(
      mapMailboxById: mailboxDashBoardController.mapMailboxById,
      selectedMailbox: selectedMailbox,
      searchQuery: searchController.searchQuery,
      isSearchEmailRunning: searchController.isSearchEmailRunning,
      selectedEmailIds: selectedEmailIds,
    );
    logTrace(
      'ThreadController::_getAllEmailSuccess():'
      'MailboxId = ${success.currentMailboxId?.asString}, '
      'ServerEmailCount = ${success.emailList.length}, '
      'DisplayedEmailCount = ${newListEmail.length}, '
      'EmailState = ${success.currentEmailState?.value}',
    );
    mailboxDashBoardController.updateEmailList(newListEmail);
    if (_folderLoadMore.paging.pagesByPosition) {
      // Pages counted by position start from the top again, so a page
      // requested against the previous rows would not line up with the new ones.
      _folderLoadMore.listLoadedFromTop();
      _syncLoadMoreStatus();
    }
    if (mailboxDashBoardController.isSelectionEnabled()) {
      if (newListEmail.isAllSelectionInActive) {
        // Selected emails left the list: leave select mode instead of an empty toolbar.
        mailboxDashBoardController.currentSelectMode.value = SelectMode.INACTIVE;
        mailboxDashBoardController.listEmailSelected.clear();
      } else {
        mailboxDashBoardController.listEmailSelected.value = listEmailSelected;
      }
    }

    if (shouldJumpToFirstEmail && listEmailController.hasClients) {
      listEmailController.jumpTo(0);
    }
  }

  void _handleOnDoneGetAllEmailSuccess(GetAllEmailSuccess success) {
    if (PlatformInfo.isWeb && mailboxDashBoardController.isEmailListDisplayed) {
      refocusMailShortcutFocus();
    }
    final emailList = success.emailList;
    log('ThreadController::_handleOnDoneGetAllEmailSuccess: EmailCount = ${emailList.length}');
    // The server collapses threads before applying the limit, so a short
    // first page means the folder is exhausted, collapsed or not.
    final hasMore = emailList.length >= ThreadConstants.maxCountEmails;
    canLoadMore = hasMore;
    if (hasMore) {
      _autoLoadMoreAfterLayout();
    }
  }

  void _handleOnDoneGetAllEmailFailure() {
    log('ThreadController::_handleOnDoneGetAllEmailFailure');
    if (PlatformInfo.isWeb && mailboxDashBoardController.isEmailListDisplayed) {
      refocusMailShortcutFocus();
    }

    _autoLoadMoreAfterLayout(onLoadMoreNotNeeded: () {
      _folderLoadMore.stopUntilNextRead();
      loadingMoreStatus.value = LoadingMoreStatus.idle;
    });
  }

  void _refreshChangesAllEmailSuccess(
    RefreshChangesAllEmailSuccess success,
    UnsignedInt requestedLimit,
  ) {
    log('ThreadController::_refreshChangesAllEmailSuccess: RefreshedMailboxId = ${success.currentMailboxId?.asString} | SELECTED_MAILBOX_ID = ${selectedMailboxId?.asString} | SELECTED_MAILBOX_NAME = ${selectedMailbox?.name?.name}');
    final currentMailboxId = success.currentMailboxId;

    if (currentMailboxId != null) {
      if (selectedMailbox?.isVirtualFolder == true) return;
      if (currentMailboxId != selectedMailboxId) return;
    }
    mailboxDashBoardController.setCurrentEmailState(success.currentEmailState);
    log('ThreadController::_refreshChangesAllEmailSuccess: COUNT = ${success.emailList.length}');
    final emailsBeforeChanges = mailboxDashBoardController.emailsInCurrentMailbox.toList();
    final emailsAfterChanges = success.emailList;
    final newListEmail = emailsAfterChanges.combine(emailsBeforeChanges);
    final emailListSynced = newListEmail.syncPresentationEmail(
      mapMailboxById: mailboxDashBoardController.mapMailboxById,
      selectedMailbox: selectedMailbox,
      searchQuery: searchController.searchQuery,
      isSearchEmailRunning: searchController.isSearchEmailRunning
    );
    mailboxDashBoardController.updateEmailList(emailListSynced);
    _listLoadGeneration++;
    if (mailboxDashBoardController.isSelectionEnabled()) {
      mailboxDashBoardController.listEmailSelected.value = listEmailSelected;
    }
    _refreshLoadMoreState(success, emailsBeforeChanges, requestedLimit);
    logTrace(
      'ThreadController::_refreshChangesAllEmailSuccess():'
      'MailboxId = ${success.currentMailboxId?.asString}, '
      'CurrentEmailCount = ${emailsBeforeChanges.length}, '
      'ServerEmailCount = ${success.emailList.length}, '
      'DisplayedEmailCount = ${emailListSynced.length}, '
      'EmailState = ${success.currentEmailState?.value}, '
      'canLoadMore = $canLoadMore',
    );

    _autoLoadMoreAfterLayout();
  }

  // A refresh shorter than its limit read the whole list, so a list known to end stays ended.
  void _refreshLoadMoreState(
    RefreshChangesAllEmailSuccess success,
    List<PresentationEmail> listedBeforeChanges,
    UnsignedInt requestedLimit,
  ) {
    if (canLoadMore) return;
    if (!_folderLoadMore.endConfirmed) {
      canLoadMore = true;
      return;
    }
    final limit = requestedLimit.value.toInt();
    if (success.emailList.length < limit) return;
    // A limit below the listed count cut the rows past it.
    if (listedBeforeChanges.length > limit) {
      canLoadMore = true;
      return;
    }
    canLoadMore = RefreshLoadMorePolicy.hasRowsPastFullRefresh(
      listed: listedBeforeChanges,
      refreshed: success.emailList,
      changedInList: _changedInSelectedList(success.emailChangeResponse),
      collapseThreads: shouldCollapseThreads,
    );
  }

  Iterable<PresentationEmail> _changedInSelectedList(EmailChangeResponse? changes) {
    final filterOption = mailboxDashBoardController.filterMessageOption.value;
    return [...?changes?.created, ...?changes?.updated]
        .where((email) => filterOption.filterEmail(email) && _hasSelectedLabel(email))
        .map((email) => email.toPresentationEmail())
        .where(_belongsToSelectedList);
  }

  // A label list holds the emails carrying its keyword, whatever their mailbox.
  bool _hasSelectedLabel(Email email) {
    if (selectedMailbox?.isLabelMailbox != true) return true;
    final keyword = selectedMailbox?.filterKeyword;
    return keyword != null && email.keywords?[KeyWordIdentifier(keyword)] == true;
  }

  void getAllEmailAction({
    bool getLatestChanges = true,
    bool forceEmailQuery = false,
  }) {
    log('ThreadController::_getAllEmailAction:getLatestChanges = $getLatestChanges');
    _listLoadGeneration++;
    _folderLoadMore.resetList();
    _syncLoadMoreStatus();
    if (_session != null &&_accountId != null) {
      consumeShownAccountState(_getEmailsInMailboxInteractor.execute(
        _session!,
        _accountId!,
        limit: ThreadConstants.defaultLimit,
        sort: EmailSortOrderType.mostRecent.getSortOrder().toNullable(),
        emailFilter: getEmailFilterForLoadMailbox(),
        propertiesCreated: EmailUtils.getPropertiesForEmailGetMethod(_session!, _accountId!),
        propertiesUpdated: EmailUtils.getPropertiesForEmailChangeMethod(
          _session!,
          _accountId!,
        ),
        getLatestChanges: getLatestChanges,
        useCache: selectedMailbox?.isCacheable ?? false,
        forceEmailQuery: forceEmailQuery,
        collapseThreads: shouldCollapseThreads,
      ), reportAs: ShownAccountLoadKind.emailList);
    } else {
      consumeState(Stream.value(Left(GetAllEmailFailure(NotFoundSessionException()))));
    }
  }

  Future<void> refreshAllEmail({bool shouldClearCache = false}) async {
    if (shouldClearCache) {
      await cachingManager.clearAllEmailAndStateCache();
    }

    if (searchController.isSearchEmailRunning) {
      consumeState(Stream.value(Right(SearchingState())));
    } else {
      consumeState(Stream.value(Right(GetAllEmailLoading())));
    }

    canLoadMore = true;
    loadingMoreStatus.value = LoadingMoreStatus.idle;
    cancelSelectEmail();

    if (searchController.isSearchEmailRunning) {
      _searchEmail(refresh: true);
    } else {
      getAllEmailAction(forceEmailQuery: forceEmailQuery);
    }
  }

  UnsignedInt get limitEmailFetched {
    // At least a page, so a new email in a short list does not cut its oldest row.
    return UnsignedInt(max(_peakEmailCount, ThreadConstants.maxCountEmails));
  }

  /// [limitEmailFetched] for a read that goes to the server, which rejects
  /// more ids than the session's maxObjectsInGet. The local cache has no cap.
  UnsignedInt get _networkLimitEmailFetched {
    final session = _session;
    final accountId = _accountId;
    final cap = session != null && accountId != null
        ? session.getMaxObjectsInGet(accountId)?.value.toInt()
        : null;
    if (cap == null) return limitEmailFetched;
    return UnsignedInt(min(limitEmailFetched.value.toInt(), cap));
  }

  void _refreshEmailChanges({required jmap.State newState}) {
    log('ThreadController::_refreshEmailChanges(): newState: $newState');
    if (_accountId == null) return;
    if (_session == null) return;
    final currentEmailState = mailboxDashBoardController.currentEmailState;
    if (currentEmailState == null) return;
    if (currentEmailState == newState) return;
    log('ThreadController::_refreshEmailChanges: websocket enqueue message:');
    _webSocketQueueHandler?.enqueue(WebSocketMessage(newState: newState));
  }

  Future<void> _handleWebSocketMessage(WebSocketMessage message) async {
    // Cleared while another account is shown, until its first email list sets it.
    if (mailboxDashBoardController.currentEmailState == null) return;
    try {
      if (searchController.isSearchEmailRunning && PlatformInfo.isWeb) {
        await _refreshChangeListEmailCache();
      } else if (selectedMailbox?.isVirtualFolder == true) {
        await _refreshChangeListEmailsInVirtualFolder();
      } else {
        await _refreshChangeListEmail();
      }
    } catch (e, stackTrace) {
      logWarning('ThreadController::_handleWebSocketMessage:Error processing state: $e');
      onError(e, stackTrace);
    } finally {
      if (mailboxDashBoardController.currentEmailState != null) {
        _webSocketQueueHandler?.removeMessagesUpToCurrent(
            mailboxDashBoardController.currentEmailState!.value);
      }
      _continueStoppedDrain();
    }
  }

  jmap.State? _advancedCursorWithMoreChanges(
    EmailChangeResponse? response,
    jmap.State? requestedState,
  ) {
    if (response == null || !response.hasMoreChanges) return null;
    final cursor = response.newStateChanges;
    // A cursor that did not move would request the same page forever.
    if (cursor == null || cursor == requestedState) return null;
    return cursor;
  }

  void _continueStoppedDrain() {
    final cursor = _stoppedDrainCursor;
    _stoppedDrainCursor = null;
    if (cursor == null) return;
    _webSocketQueueHandler?.enqueue(WebSocketMessage(newState: cursor));
  }

  // A collapsed refresh reads the server, the others read the cache.
  UnsignedInt _refreshLimit({required bool collapseThreads}) =>
      collapseThreads ? _networkLimitEmailFetched : limitEmailFetched;

  Future<Either<Failure, Success>> _refreshChangeListEmailCache({
    bool collapseThreads = false,
    UnsignedInt? limit,
  }) async {
    final refreshState = await awaitShownAccountState(_refreshChangesEmailsInMailboxInteractor.execute(
      _session!,
      _accountId!,
      mailboxDashBoardController.currentEmailState!,
      sort: EmailSortOrderType.mostRecent.getSortOrder().toNullable(),
      limit: limit ?? _refreshLimit(collapseThreads: collapseThreads),
      propertiesCreated: EmailUtils.getPropertiesForEmailGetMethod(
        _session!,
        _accountId!,
      ),
      propertiesUpdated: EmailUtils.getPropertiesForEmailChangeMethod(
        _session!,
        _accountId!,
      ),
      emailFilter: getEmailFilterForLoadMailbox(),
      collapseThreads: collapseThreads,
    ));

    final failureException = refreshState.fold(
      (failure) => failure is FeatureFailure ? failure.exception : null,
      (_) => null,
    );
    // James answers cannotCalculateChanges as a Left; retrying the same state stays stuck.
    if (failureException is CannotCalculateChangesMethodResponseException) {
      await _reloadFromClearedEmailCache();
    }

    refreshState.fold(
      (failure) {},
      (success) {
        if (success is RefreshChangesAllEmailSuccess) {
          refreshThreadDetail(success.emailChangeResponse);
        }
      },
    );

    return refreshState;
  }

  Future<void> _refreshChangeListEmail() async {
    log('ThreadController::_refreshChangeListEmail:');
    final collapseThreads = shouldCollapseThreads;
    // A refresh replaces the list from the top, which shifts pages counted by
    // position, so load-more waits for it. A date cursor stays valid and a
    // running page is kept.
    final holdLoadMore = _folderLoadMore.paging.pagesByPosition;
    if (holdLoadMore) _holdLoadMoreForRefresh();
    try {
      final requestedState = mailboxDashBoardController.currentEmailState;
      final requestedLimit = _refreshLimit(collapseThreads: collapseThreads);
      final refreshViewState = await _refreshChangeListEmailCache(
        collapseThreads: collapseThreads,
        limit: requestedLimit,
      );

      // The cache is already synced, as in the web search branch of
      // _handleWebSocketMessage.
      if (_webSearchOwnsList) return;

      final refreshState = refreshViewState
          .foldSuccessWithResult<RefreshChangesAllEmailSuccess>();

      dispatchState(refreshViewState);

      if (refreshState is RefreshChangesAllEmailSuccess) {
        _refreshChangesAllEmailSuccess(refreshState, requestedLimit);
        _stoppedDrainCursor = _advancedCursorWithMoreChanges(
          refreshState.emailChangeResponse,
          requestedState,
        );
      } else if (refreshState != null) {
        onDataFailureViewState(refreshState);
      }
    } finally {
      if (holdLoadMore) _releaseLoadMoreAfterRefresh();
    }
  }

  Future<void> _refreshChangeListEmailsInVirtualFolder() async {
    log('ThreadController::_refreshChangeListEmailsInVirtualFolder:');
    // The refresh replaces the whole list, so a page appended meanwhile would
    // be overwritten. Load-more waits for it and runs once it has landed.
    _holdLoadMoreForRefresh();
    try {
      await _refreshChangeListEmailCache();

      final viewState = await awaitShownAccountState(_getEmailsInMailboxInteractor
          .execute(
            _session!,
            _accountId!,
            limit: _networkLimitEmailFetched,
            sort: EmailSortOrderType.mostRecent.getSortOrder().toNullable(),
            emailFilter: getEmailFilterForLoadMailbox(),
            propertiesCreated: EmailUtils.getPropertiesForEmailGetMethod(
              _session!,
              _accountId!,
            ),
            propertiesUpdated: EmailUtils.getPropertiesForEmailChangeMethod(
              _session!,
              _accountId!,
            ),
            useCache: false,
            forceEmailQuery: shouldCollapseThreads,
            collapseThreads: shouldCollapseThreads,
          ));

      dispatchState(viewState);

      final emailSuccessState = viewState
          .foldSuccessWithResult<GetAllEmailSuccess>();

      if (emailSuccessState is GetAllEmailSuccess) {
        _getAllEmailSuccess(emailSuccessState, shouldJumpToFirstEmail: false);
        _handleOnDoneGetAllEmailSuccess(emailSuccessState);
      } else if (emailSuccessState != null) {
        onDataFailureViewState(emailSuccessState);
        _handleOnDoneGetAllEmailFailure();
      }
    } finally {
      _releaseLoadMoreAfterRefresh();
    }
  }

  // A search that started during the refresh owns the list and its status.
  bool get _webSearchOwnsList =>
      searchController.isSearchEmailRunning && PlatformInfo.isWeb;

  void _syncLoadMoreStatus() {
    loadingMoreStatus.value = _folderLoadMore.status;
  }

  void _holdLoadMoreForRefresh() {
    _folderLoadMore.holdForRefresh();
    _syncLoadMoreStatus();
  }

  void _releaseLoadMoreAfterRefresh() {
    final resume = _folderLoadMore.releaseAfterRefresh();
    if (_webSearchOwnsList) return;
    _syncLoadMoreStatus();
    if (resume) _loadMoreEmails();
  }

  void _loadMoreEmails() {
    log('ThreadController::_loadMoreEmails()::canLoadMore = $canLoadMore');
    if (!canLoadMore || loadingMoreStatus.value.isRunning) return;

    if (_session != null && _accountId != null) {
      final collapseThreads = shouldCollapseThreads;
      final request = _folderLoadMore.begin(
        mailboxDashBoardController.emailsInCurrentMailbox,
      );
      if (request == null) return;

      final cursor = request.cursor;
      final oldestEmail = cursor.oldestEmail;
      final useCache = selectedMailbox?.isCacheable ?? false;
      final filterOption = mailboxDashBoardController.filterMessageOption.value;

      logTrace(
        'ThreadController::_loadMoreEmails: '
        'OldestEmailID = ${oldestEmail?.id?.asString}, '
        'Position = ${cursor.position}, '
        'useCache = $useCache, '
        'filterOption = ${filterOption.name}',
      );

      _syncLoadMoreStatus();
      consumeShownAccountState(_loadMoreEmailsInMailboxInteractor.execute(
        GetEmailRequest(
          _session!,
          _accountId!,
          limit: ThreadConstants.defaultLimit,
          position: cursor.position,
          sort: EmailSortOrderType.mostRecent.getSortOrder().toNullable(),
          filterOption: mailboxDashBoardController.filterMessageOption.value,
          filter: getFilterConditionForLoadMailbox(oldestEmail: oldestEmail),
          properties: EmailUtils.getPropertiesForEmailGetMethod(_session!, _accountId!),
          lastEmailId: oldestEmail?.id,
          useCache: useCache,
          collapseThreads: collapseThreads,
        )
      ).where((_) => _folderLoadMore.accepts(request.token)));
    } else {
      consumeState(
        Stream.value(Left(LoadMoreEmailsFailure(NotFoundSessionException()))),
      );
    }
  }

  bool _belongsToSelectedList(PresentationEmail email) {
    return _belongToCurrentMailboxId(email) ||
        selectedMailbox?.isVirtualFolder == true ||
        selectedMailbox?.isLabelMailbox == true;
  }

  bool _belongToCurrentMailboxId(PresentationEmail email) {
    return email.mailboxIds != null && email.mailboxIds!.keys.contains(selectedMailboxId);
  }

  void _loadMoreEmailsSuccess(LoadMoreEmailsSuccess success) {
    final emailList = success.emailList;
    final appendableList = validateListEmailsLoadMore(emailList);

    logTrace(
      'ThreadController::_loadMoreEmailsSuccess: '
      'ServerEmailCount = ${emailList.length}, '
      'EmailAppendableCount = ${appendableList.length}',
    );

    if (appendableList.isNotEmpty) {
      mailboxDashBoardController.emailsInCurrentMailbox.addAll(appendableList);
    }

    _folderLoadMore.pageLoaded(
      serverCount: success.serverEmailCount,
      appendedCount: appendableList.length,
    );
    _syncLoadMoreStatus();
    if (canLoadMore) {
      _autoLoadMoreAfterLayout();
    }
  }

  List<PresentationEmail> validateListEmailsLoadMore(List<PresentationEmail> emailList) {
    log('ThreadController::validateListEmailsLoadMore: BEFORE_EMAIL_LIST = ${emailList.length}');
    final appendableList = _withoutListedRows(
      emailList.where(_belongsToSelectedList),
    ).syncPresentationEmail(
      mapMailboxById: mailboxDashBoardController.mapMailboxById,
      selectedMailbox: selectedMailbox,
      searchQuery: searchController.searchQuery,
      isSearchEmailRunning: searchController.isSearchEmailRunning,
    );
    log('ThreadController::validateListEmailsLoadMore: AFTER_EMAIL_LIST = ${appendableList.length}');
    return appendableList;
  }

  /// Keeps the [rows] that match no listed row, by the row key of the
  /// current paging.
  List<PresentationEmail> _withoutListedRows(Iterable<PresentationEmail> rows) {
    final rowKey = _folderLoadMore.paging.rowKey;
    final listedKeys =
        mailboxDashBoardController.emailsInCurrentMailbox.map(rowKey).toSet();
    return rows.where((row) => !listedKeys.contains(rowKey(row))).toList();
  }

  SelectMode getSelectMode(PresentationEmail presentationEmail, PresentationEmail? selectedEmail) {
    return presentationEmail.id == selectedEmail?.id
      ? SelectMode.ACTIVE
      : SelectMode.INACTIVE;
  }

  Tuple2<StartRangeSelection,EndRangeSelection> _getSelectionEmailsRange(PresentationEmail presentationEmailSelected) {
    final emailsInCurrentMailbox = mailboxDashBoardController.emailsInCurrentMailbox;
    final emailSelectedIndex = emailsInCurrentMailbox
      .indexWhere((e) => e.id == presentationEmailSelected.id);
    final latestEmailSelectedOrUnselectedIndex = emailsInCurrentMailbox
      .indexWhere((e) => e.id == latestEmailSelectedOrUnselected.value?.id);
    if (emailSelectedIndex > latestEmailSelectedOrUnselectedIndex) {
      return Tuple2(latestEmailSelectedOrUnselectedIndex, emailSelectedIndex);
    } else {
      return Tuple2(emailSelectedIndex, latestEmailSelectedOrUnselectedIndex);
    }
  }

  bool _checkAllowMakeRangeEmailsSelected(Tuple2<StartRangeSelection,EndRangeSelection> selectionEmailsRange) {
    final emailsInCurrentMailbox = mailboxDashBoardController.emailsInCurrentMailbox;
    return latestEmailSelectedOrUnselected.value?.selectMode == SelectMode.ACTIVE &&
      !emailsInCurrentMailbox.sublist(selectionEmailsRange.value1, selectionEmailsRange.value2).every((e) => e.selectMode == SelectMode.ACTIVE) ||
      latestEmailSelectedOrUnselected.value?.selectMode == SelectMode.INACTIVE &&
      emailsInCurrentMailbox.sublist(selectionEmailsRange.value1, selectionEmailsRange.value2).every((e) => e.selectMode == SelectMode.INACTIVE);
  }

  void _applySelectModeToRangeEmails(Tuple2<StartRangeSelection,EndRangeSelection> selectionEmailsRange, SelectMode selectMode) {
    final newEmailList = mailboxDashBoardController.emailsInCurrentMailbox
      .asMap()
      .map((index, email) {
        return MapEntry(index, index >= selectionEmailsRange.value1 && index <= selectionEmailsRange.value2 ? email.toSelectedEmail(selectMode: selectMode) : email);
      })
      .values
      .toList();
    mailboxDashBoardController.updateEmailList(newEmailList);
  }

  void _rangeSelectionEmailsAction(PresentationEmail presentationEmailSelected) {
    final selectionEmailsRange = _getSelectionEmailsRange(presentationEmailSelected);

    if (_checkAllowMakeRangeEmailsSelected(selectionEmailsRange)) {
      _applySelectModeToRangeEmails(selectionEmailsRange, SelectMode.ACTIVE);
    } else {
      _applySelectModeToRangeEmails(selectionEmailsRange, SelectMode.INACTIVE);
    }
  }

  void selectEmail(PresentationEmail presentationEmailSelected) {
    final emailsInCurrentMailbox = mailboxDashBoardController.emailsInCurrentMailbox;
    var shouldSelectEmailRange = false;
    if (rangeSelectionMode) {
      final latestEmail = latestEmailSelectedOrUnselected.value;
      if (latestEmail != null) {
        shouldSelectEmailRange = latestEmail.id != presentationEmailSelected.id;
      }
    }

    if (shouldSelectEmailRange) {
      _rangeSelectionEmailsAction(presentationEmailSelected);
    } else {
      final newEmailList = emailsInCurrentMailbox
        .map((email) => email.id == presentationEmailSelected.id ? email.toggleSelect() : email)
        .toList();
      mailboxDashBoardController.updateEmailList(newEmailList);
    }

    latestEmailSelectedOrUnselected.value = emailsInCurrentMailbox
      .firstWhereOrNull((e) => e.id == presentationEmailSelected.id);

    if (PlatformInfo.isWeb) {
      refocusMailShortcutFocus();
    }

    if (mailboxDashBoardController.emailsInCurrentMailbox.isAllSelectionInActive) {
      mailboxDashBoardController.currentSelectMode.value = SelectMode.INACTIVE;
      mailboxDashBoardController.listEmailSelected.clear();
    } else {
      if (mailboxDashBoardController.currentSelectMode.value == SelectMode.INACTIVE) {
        mailboxDashBoardController.currentSelectMode.value = SelectMode.ACTIVE;
      }
      mailboxDashBoardController.listEmailSelected.value = listEmailSelected;
    }
  }

  void setSelectAllEmailAction() {
    final newEmailList = mailboxDashBoardController.emailsInCurrentMailbox
      .map((email) => email.toSelectedEmail(selectMode: SelectMode.ACTIVE))
      .toList();
    mailboxDashBoardController.updateEmailList(newEmailList);
    mailboxDashBoardController.currentSelectMode.value = SelectMode.ACTIVE;
    mailboxDashBoardController.listEmailSelected.value = listEmailSelected;
    if (PlatformInfo.isWeb) {
      refocusMailShortcutFocus();
    }
  }

  List<PresentationEmail> get listEmailSelected =>
    mailboxDashBoardController.emailsInCurrentMailbox.listEmailSelected;

  void cancelSelectEmail() {
    if (mailboxDashBoardController.currentSelectMode.value == SelectMode.INACTIVE) {
      return;
    }
    final newEmailList = mailboxDashBoardController.emailsInCurrentMailbox
      .map((email) => email.toSelectedEmail(selectMode: SelectMode.INACTIVE))
      .toList();
    mailboxDashBoardController.updateEmailList(newEmailList);
    mailboxDashBoardController.currentSelectMode.value = SelectMode.INACTIVE;
    mailboxDashBoardController.listEmailSelected.clear();
  }

  void filterMessagesAction(FilterMessageOption filterOption) {
    final newFilterOption = mailboxDashBoardController.filterMessageOption.value == filterOption
        ? FilterMessageOption.all
        : filterOption;

    mailboxDashBoardController.filterMessageOption.value = newFilterOption;

    if (currentContext != null && currentOverlayContext != null) {
      appToast.showToastMessage(
        currentOverlayContext!,
        newFilterOption.getMessageToast(currentContext!),
        leadingSVGIcon: newFilterOption.getIconToast(imagePaths));
    }

    if (isSearchActive) {
      _searchEmail();
    } else {
      refreshAllEmail();
    }
  }

  bool get isSearchActive => searchController.isSearchEmailRunning;

  void clearTextSearch() {
    searchController.clearTextSearch();
  }

  @visibleForTesting
  void searchEmail() => _searchEmail();

  void _searchEmail({bool refresh = false}) {
    final context = _dispatchContext;
    if (context == null) {
      _searchExecutionObserver.onSearchFailure(
        SearchEmailFailure(NotFoundSessionException()),
      );
      return;
    }
    _searchService.dispatch(
      refresh
          ? RefreshChangesIntent(
              currentCount:
                  mailboxDashBoardController.emailsInCurrentMailbox.length,
            )
          : const NewSearchIntent(),
      context,
    );
  }

  void _replaceBrowserHistory() {
    if (PlatformInfo.isWeb) {
      RouteUtils.replaceBrowserHistory(
        title: 'SearchEmail',
        url: RouteUtils.createUrlWebLocationBar(
          AppRoutes.dashboard,
          router: NavigationRouter(
            mailboxId: _searchEmailFilter.mailbox?.mailboxId,
            searchQuery: searchQuery,
            dashboardType: DashboardType.search
          )
        )
      );
    }
  }

  @visibleForTesting
  void searchMoreEmails() => _searchMoreEmails();

  void _searchMoreEmails() {
    if (!canSearchMore) return;

    final currentEmailList = mailboxDashBoardController.emailsInCurrentMailbox;
    if (currentEmailList.isEmpty) return;

    final context = _dispatchContext;
    if (context == null) return;

    final lastEmail = currentEmailList.last;
    _searchService.dispatch(
      LoadMoreIntent(
        currentCount: currentEmailList.length,
        lastEmailDate: lastEmail.receivedAt,
        lastEmailId: lastEmail.id,
      ),
      context,
    );
  }

  void pressEmailSelectionAction(
    EmailActionType actionType,
    List<PresentationEmail> selectionEmail
  ) {
    final handlers = <EmailActionType, void Function(List<PresentationEmail>)>{
      EmailActionType.markAsRead: (emails) {
        cancelSelectEmail();
        markAsReadSelectedMultipleEmail(emails, ReadActions.markAsRead);
      },
      EmailActionType.markAsUnread: (emails) {
        cancelSelectEmail();
        markAsReadSelectedMultipleEmail(emails, ReadActions.markAsUnread);
      },
      EmailActionType.markAsStarred: (emails) {
        cancelSelectEmail();
        markAsStarSelectedMultipleEmail(emails, MarkStarAction.markStar);
      },
      EmailActionType.unMarkAsStarred: (emails) {
        cancelSelectEmail();
        markAsStarSelectedMultipleEmail(emails, MarkStarAction.unMarkStar);
      },
      EmailActionType.moveToMailbox: (emails) =>
          moveEmailsToMailbox(emails, onCallbackAction: cancelSelectEmail),
      EmailActionType.moveToTrash: (emails) {
        cancelSelectEmail();
        moveEmailsToTrash(emails);
      },
      EmailActionType.deletePermanently:
          _handleDeletePermanentlySelectionEmails,
      EmailActionType.moveToSpam: (emails) {
        cancelSelectEmail();
        moveEmailsToSpam(emails);
      },
      EmailActionType.unSpam: (emails) {
        cancelSelectEmail();
        unSpamSelectedMultipleEmail(emails);
      },
      EmailActionType.archiveMessage: (emails) {
        cancelSelectEmail();
        moveEmailsToArchive(emails);
      },
      EmailActionType.compose: (_) =>
          mailboxDashBoardController.openComposer(ComposerArguments()),
      EmailActionType.labelAs: (emails) {
        openChooseLabelModal(emails);
      },
    };
    handlers[actionType]?.call(selectionEmail);
  }

  void _handleDeletePermanentlySelectionEmails(List<PresentationEmail> selectionEmail) {
    final mailboxContainCurrent = isSearchActive
        ? selectionEmail.getCurrentMailboxContain(mailboxDashBoardController.mapMailboxById)
        : selectedMailbox;
    if (mailboxContainCurrent != null && currentContext != null) {
      deleteSelectionEmailsPermanently(
        currentContext!,
        DeleteActionType.multiple,
        listEmails: selectionEmail,
        mailboxCurrent: mailboxContainCurrent,
        onCancelSelectionEmail: cancelSelectEmail,
      );
    }
  }

  void openChooseLabelModal(List<PresentationEmail> selectionEmail) {
    Get.find<AddListLabelToListEmailsDelegate>().openChooseLabelModal(
      selectedEmails: selectionEmail,
      imagePaths: imagePaths,
      onCancel: cancelSelectEmail,
      onSync: mailboxDashBoardController.syncListLabelForListEmail,
    );
  }

  void handleEmailActionType(
    EmailActionType actionType,
    PresentationEmail selectedEmail,
    PresentationMailbox? mailboxContain,
  ) {
    switch(actionType) {
      case EmailActionType.preview:
        if (mailboxContain?.isDrafts == true) {
          editDraftEmail(
            presentationEmail: selectedEmail,
            draftMailboxId: mailboxContain!.id,
          );
        } else if (mailboxContain?.isTemplates == true) {
          editAsNewEmail(selectedEmail, savedEmailTemplateId: selectedEmail.id);
        } else {
          previewEmail(selectedEmail);
        }
        break;
      case EmailActionType.selection:
        selectEmail(selectedEmail);
        break;
      case EmailActionType.markAsRead:
        markAsEmailRead(selectedEmail, ReadActions.markAsRead, MarkReadAction.tap);
        break;
      case EmailActionType.markAsUnread:
        markAsEmailRead(selectedEmail, ReadActions.markAsUnread, MarkReadAction.tap);
        break;
      case EmailActionType.markAsStarred:
        markAsStarEmail(selectedEmail, MarkStarAction.markStar);
        break;
      case EmailActionType.unMarkAsStarred:
        markAsStarEmail(selectedEmail, MarkStarAction.unMarkStar);
        break;
      case EmailActionType.moveToMailbox:
        moveToMailbox(selectedEmail, mailboxContain: mailboxContain);
        break;
      case EmailActionType.moveToTrash:
        moveToTrash(selectedEmail, mailboxContain: mailboxContain);
        break;
      case EmailActionType.deletePermanently:
        if (currentContext != null) {
          deleteEmailPermanently(currentContext!, selectedEmail);
        }
        break;
      case EmailActionType.moveToSpam:
        moveToSpam(selectedEmail, mailboxContain: mailboxContain);
        break;
      case EmailActionType.unSpam:
        unSpam(selectedEmail);
        break;
      case EmailActionType.openInNewTab:
        openEmailInNewTabAction(selectedEmail);
        break;
      case EmailActionType.archiveMessage:
        archiveMessage(selectedEmail);
        break;
      case EmailActionType.editAsNewEmail:
        editAsNewEmail(selectedEmail);
        break;
      default:
        break;
    }
  }

  bool get isMailboxTrash => selectedMailbox?.isTrash == true;

  void openMailboxLeftMenu() {
    mailboxDashBoardController.openMailboxMenuDrawer();
  }

  void goToSearchView() {
    SearchEmailBindings().dependencies();
    _replaceBrowserHistory();
    searchController.activateSimpleSearch();
    mailboxDashBoardController.dispatchRoute(DashboardRoutes.searchEmail);
  }

  void calculateDragValue(PresentationEmail? currentPresentationEmail) {
    if (currentPresentationEmail != null) {
      if (currentPresentationEmail.id != null && mailboxDashBoardController.listEmailSelected.findEmail(currentPresentationEmail.id!) != null){
        listEmailDrag.clear();
        listEmailDrag.addAll(mailboxDashBoardController.listEmailSelected);
      } else {
        listEmailDrag.clear();
        listEmailDrag.add(currentPresentationEmail);
      }
    }
  }

  PresentationEmail generateEmailByPlatform(PresentationEmail currentEmail) {
    if (PlatformInfo.isWeb) {
      final route = RouteUtils.createUrlWebLocationBar(
        AppRoutes.dashboard,
        router: NavigationRouter(
          emailId: currentEmail.id,
          mailboxId: isSearchActive
            ? currentEmail.mailboxContain?.mailboxId
            : selectedMailboxId,
          searchQuery: isSearchActive
            ? searchQuery
            : null,
          dashboardType: isSearchActive
            ? DashboardType.search
            : DashboardType.normal
        )
      );
      final emailOnWeb = currentEmail.withRouteWeb(route);
      return emailOnWeb;
    } else {
      return currentEmail;
    }
  }

  /// A delegated link may outlive its email, so it opens Inbox instead of the unknown page.
  void _openMissingEmailFromLocationBar(GetEmailByIdFailure failure) {
    if (failure.exception is NotFoundEmailException &&
        shownAccountCapabilities.opensInboxForMissingLinkTarget) {
      mailboxDashBoardController.dispatchMailboxUIAction(SystemBackToInboxAction());
    } else {
      popAndPush(AppRoutes.unknownRoutePage);
    }
  }

  void _getEmailByIdFromLocationBar(
    EmailId emailId,
    {
      PresentationMailbox? mailboxContain,
    }
  ) {
    if (_session != null && _accountId != null) {
      consumeShownAccountState(_getEmailByIdInteractor.execute(
        _session!,
        _accountId!,
        emailId,
        properties: EmailUtils.getPropertiesForEmailGetMethod(_session!, _accountId!),
        mailboxContain: mailboxContain,
      ));
    } else {
      logWarning('ThreadController::_getEmailByIdFromLocationBar: session & accountId is NULL');
      popAndPush(AppRoutes.unknownRoutePage);
    }
  }

  void _openEmailInsideMailboxFromLocationBar(
    PresentationEmail email,
    PresentationMailbox mailboxContain
  ) {
    final presentationEmailWithRouter = email.withRouteWeb(RouteUtils.createUrlWebLocationBar(
      AppRoutes.dashboard,
      router: NavigationRouter(
        emailId: email.id,
        mailboxId: mailboxContain.browserRouteMailboxId,
        labelId: mailboxContain.labelId,
        dashboardType: DashboardType.normal
      )
    ));
    handleEmailActionType(
      EmailActionType.preview,
      presentationEmailWithRouter,
      mailboxContain,
    );
  }

  void _openEmailWithoutMailboxFromLocationBar(PresentationEmail email) {
    final mailboxContain = email.findMailboxContain(mailboxDashBoardController.mapMailboxById);
    if (mailboxContain != null) {
      mailboxDashBoardController.setSelectedMailbox(mailboxContain);
      final presentationEmailWithRouter = email.withRouteWeb(RouteUtils.createUrlWebLocationBar(
        AppRoutes.dashboard,
        router: NavigationRouter(
          emailId: email.id,
          mailboxId: mailboxContain.mailboxId,
          dashboardType: DashboardType.normal
        )
      ));
      handleEmailActionType(
        EmailActionType.preview,
        presentationEmailWithRouter,
        mailboxContain,
      );
    } else {
      searchController.enableSearch();
      _searchEmail();

      final presentationEmailWithRouter = email.withRouteWeb(RouteUtils.createUrlWebLocationBar(
        AppRoutes.dashboard,
        router: NavigationRouter(
          emailId: email.id,
          dashboardType: DashboardType.search
        )
      ));
      handleEmailActionType(
        EmailActionType.preview,
        presentationEmailWithRouter,
        mailboxContain,
      );
    }
  }

  void _openEmailSearchedFromLocationBar({
    required PresentationEmail email,
    SearchQuery? searchQuery,
  }) {
    final presentationEmailWithRouter = email.withRouteWeb(RouteUtils.createUrlWebLocationBar(
      AppRoutes.dashboard,
      router: NavigationRouter(
        emailId: email.id,
        searchQuery: searchQuery,
        dashboardType: DashboardType.search
      )
    ));
    handleEmailActionType(
      EmailActionType.preview,
      presentationEmailWithRouter,
      email.findMailboxContain(mailboxDashBoardController.mapMailboxById),
    );
  }

  void onDragMailBox(bool isDrag) {
    mailboxDashBoardController.onDragMailbox(isDrag);
  }

  Future<bool> swipeEmailAction(
    PresentationEmail email,
    DismissDirection direction,
  ) async {
    if (direction == DismissDirection.startToEnd) {
      ReadActions readActions = !email.hasRead ? ReadActions.markAsRead : ReadActions.markAsUnread;
      markAsEmailRead(email, readActions, MarkReadAction.swipeOnThread);
    } else if (direction == DismissDirection.endToStart) {
      archiveMessage(email);
    }
    return false;
  }

  DismissDirection getSwipeDirection(bool isWebDesktop, SelectMode selectMode, PresentationEmail email) {
    if (isWebDesktop) {
      return DismissDirection.none;
    } 
    
    if (selectMode == SelectMode.ACTIVE) {
      return DismissDirection.none;
    }

    return isInArchiveMailbox(email) ||
            !hasArchiveMailbox() ||
            email.mailboxContain?.isChildOfTeamMailboxes == true
        ? DismissDirection.startToEnd
        : DismissDirection.horizontal;
  }

  bool isInArchiveMailbox(PresentationEmail email) => email.mailboxContain?.isArchive == true;

  void scrollToTop() {
    if (listEmailController.hasClients) {
      listEmailController.animateTo(0, duration: const Duration(milliseconds: 500), curve: Curves.fastOutSlowIn);
    }
  }

  void _handleOpenEmailSearchedFromLocationBar({
    required EmailId emailId,
    SearchQuery? searchQuery,
  }) {
    searchController.enableSearch();
    if (searchQuery != null) {
      searchController.updateTextSearch(searchQuery.value);
      searchController.updateFilterEmail(
        textOption: Some(searchQuery),
        sortOrderTypeOption: Some(mailboxDashBoardController.currentSortOrder),
      );
      if (currentContext != null) {
        FocusScope.of(currentContext!).unfocus();
      }
      searchController.searchFocus.unfocus();
    }
    _searchEmail();
    _getEmailByIdFromLocationBar(emailId);
    mailboxDashBoardController.clearDashBoardAction();
  }

  void _handleSearchEmailFromLocationBar(SearchQuery searchQuery) {
    dispatchState(Right(SearchingState()));
    searchController.enableSearch();
    searchController.updateTextSearch(searchQuery.value);
    searchController.updateFilterEmail(
      textOption: Some(searchQuery),
      sortOrderTypeOption: Some(mailboxDashBoardController.currentSortOrder),
    );
    if (currentContext != null) {
      FocusScope.of(currentContext!).unfocus();
    }
    searchController.searchFocus.unfocus();
    _searchEmail();
    mailboxDashBoardController.clearDashBoardAction();
  }

  void handleLoadMoreEmailsRequest() {
    log('ThreadController::handleLoadMoreEmailsRequest:');
    if (isSearchActive) {
      _searchMoreEmails();
    } else  {
      _loadMoreEmails();
    }
  }
}
