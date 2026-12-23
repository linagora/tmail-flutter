import 'package:equatable/equatable.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';

part 'drive_save_progress_notifier.g.dart';

/// Files finished and files in one queue run: the "n/m" of the Save all button.
class SaveQueueProgress with EquatableMixin {
  final int done;
  final int total;

  const SaveQueueProgress({required this.done, required this.total});

  @override
  List<Object?> get props => [done, total];
}

/// Progress of every queue of one conversation view, by email key.
/// A queue is present from its first file until its run ends or is stopped.
@riverpod
class DriveSaveProgress extends _$DriveSaveProgress {
  @override
  Map<String, SaveQueueProgress> build(DriveSaveScopeKey key) => const {};

  void publish(Map<String, SaveQueueProgress> progress) => state = progress;
}
