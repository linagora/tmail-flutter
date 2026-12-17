import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';

part 'drive_lookup_asked_provider.g.dart';

/// Emails whose LOOKUP this conversation view has started: a due LOOKUP
/// shows Checking only until it is asked, so one that gets no answer ends idle.
@riverpod
class DriveLookupAsked extends _$DriveLookupAsked {
  @override
  Set<String> build(DriveSaveScopeKey key) => const {};

  void mark(String emailKey) => state = {...state, emailKey};
}
