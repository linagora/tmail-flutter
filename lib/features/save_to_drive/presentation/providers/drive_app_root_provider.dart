import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_repository_provider.dart';
import 'package:workplace/data/utils/drive_app_url_resolver.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/workplace_request_context.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

part 'drive_app_root_provider.g.dart';

Duration? _noAutomaticRetry(int retryCount, Object error) => null;

@Riverpod(keepAlive: true, retry: _noAutomaticRetry)
Future<Uri> driveAppRoot(Ref ref, Uri platformUrl) async {
  final repo = ref.watch(workplaceRepositoryProvider);
  final flat = await ref.read(workplaceAccessModeRunnerProvider).run(
    platformUrl,
    WorkplaceClosureCall<bool>(
      BridgePolicy.bearerReplay,
      (mode) => repo.hasFlatSubdomains(WorkplaceRequestContext(
        platformUrl: platformUrl,
        accessMode: mode,
      )),
    ),
  );
  return DriveAppUrlResolver.driveAppUrl(platformUrl, flatSubdomains: flat);
}
