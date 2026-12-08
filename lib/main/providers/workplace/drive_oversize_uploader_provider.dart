import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_repository_provider.dart';
import 'package:workplace/domain/usecase/upload_drive_file_interactor.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';

part 'drive_oversize_uploader_provider.g.dart';

typedef DriveOversizeUploader = ({
  WorkplaceAccessModeRunner runner,
  UploadDriveFileInteractor interactor,
});

@Riverpod(keepAlive: true)
DriveOversizeUploader driveOversizeUploader(Ref ref) => (
      runner: ref.watch(workplaceAccessModeRunnerProvider),
      interactor: UploadDriveFileInteractor(ref.watch(workplaceRepositoryProvider)),
    );
