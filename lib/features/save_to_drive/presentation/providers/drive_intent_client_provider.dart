import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_repository_provider.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';
import 'package:workplace/presentation/intent_client/drive_intent_creator.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/headless_drive_intent_host.dart';

part 'drive_intent_client_provider.g.dart';

@Riverpod(keepAlive: true)
DriveIntentClient driveIntentClient(Ref ref) {
  return DriveIntentClient(
    creator: DriveIntentCreator(ref.watch(workplaceRepositoryProvider)),
    protocol: DriveIntentProtocol(),
    hostFactory: () => HeadlessDriveIntentHost(),
  );
}
