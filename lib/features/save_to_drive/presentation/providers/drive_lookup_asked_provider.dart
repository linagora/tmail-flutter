import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';

part 'drive_lookup_asked_provider.g.dart';

/// Emails this conversation view has opened or asked a LOOKUP for: a due LOOKUP
/// shows Checking only until then, so one that is skipped or gets no answer ends idle.
@riverpod
class DriveLookupAsked extends _$DriveLookupAsked {
  @override
  Set<String> build(DriveSaveScopeKey key) => const {};

  void mark(String emailKey) => state = {...state, emailKey};

  /// The email's attachments left the view: its next show is due again.
  /// Deferred because it is called from a dispose.
  void unmarkLater(String emailKey) => scheduleMicrotask(() {
        if (ref.mounted) state = {...state}..remove(emailKey);
      });
}
