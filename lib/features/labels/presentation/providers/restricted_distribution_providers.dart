import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:labels/utils/labels_constants.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/labels/data/datasource_impl/label_datasource_impl.dart';
import 'package:tmail_ui_user/features/labels/data/network/label_api.dart';
import 'package:tmail_ui_user/features/labels/data/repository/label_repository_impl.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/domain/state/get_all_label_state.dart';
import 'package:tmail_ui_user/features/labels/domain/usecases/get_all_label_interactor.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/listener/label_change_listener.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';
import 'package:uuid/uuid.dart';

part 'restricted_distribution_providers.g.dart';

/// Its own chain: the label bindings exist only while the label setting is on.
@riverpod
GetAllLabelInteractor restrictedDistributionLabelInteractor(Ref ref) =>
    GetAllLabelInteractor(
      LabelRepositoryImpl(
        LabelDatasourceImpl(
          LabelApi(Get.find<HttpClient>(), Get.find<Uuid>()),
          Get.find<RemoteExceptionThrower>(),
        ),
      ),
    );

/// Retries without end: a status left unknown hides Forward with no banner to explain it.
Duration? retryRestrictedDistributionLoad(int retryCount, Object error) =>
    ProviderContainer.defaultRetry(math.min(retryCount, 5), error);

/// One `Label/get` per shown account, whatever the label setting, again on each pushed label change and each
/// return of the app to the screen. A failed load throws and is retried.
@Riverpod(keepAlive: true, retry: retryRestrictedDistributionLoad)
Future<RestrictedDistributionStatus> restrictedDistributionLoad(Ref ref) async {
  final (accountId, hasLabels) = ref.watch(activeAccountProvider.select((account) => (
        account?.accountId,
        account?.supportsCapability(LabelsConstants.labelsCapability) ?? false,
      )));
  if (accountId == null) return RestrictedDistributionStatus.unknown;
  if (!hasLabels) return RestrictedDistributionStatus.off;

  _reloadOnLabelChange(ref, accountId);

  final interactor = ref.read(restrictedDistributionLabelInteractorProvider);
  final result = await interactor.execute(accountId).last;
  // Thrown, not read as "no label", so Riverpod retries with backoff while the guards stay closed.
  final success = result.fold((failure) => throw failure, (success) => success);
  return RestrictedDistribution.status(
    hasLabelsCapability: true,
    labels: success is GetAllLabelSuccess ? success.labels : null,
  );
}

/// The label list only reaches this client by push while the label setting is on, hence the reload on show.
void _reloadOnLabelChange(Ref ref, AccountId accountId) {
  final labelChanges = LabelChangeListener.instance.labelChanges
      .where((changed) => changed == accountId)
      .listen((_) => ref.invalidateSelf());
  final lifecycle = AppLifecycleListener(onShow: ref.invalidateSelf);
  ref.onDispose(() {
    labelChanges.cancel();
    lifecycle.dispose();
  });
}

/// [RestrictedDistributionStatus.unknown] while loading or failed. A refresh of the same account keeps its value,
/// a reload for another account does not.
@Riverpod(keepAlive: true)
RestrictedDistributionStatus restrictedDistributionStatus(Ref ref) {
  final load = ref.watch(restrictedDistributionLoadProvider);
  final isLoadingWithoutValue = load.isLoading && !load.isRefreshing;
  if (load.hasError || isLoadingWithoutValue) return RestrictedDistributionStatus.unknown;
  return load.value ?? RestrictedDistributionStatus.unknown;
}
