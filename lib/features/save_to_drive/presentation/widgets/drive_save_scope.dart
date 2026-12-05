import 'package:flutter/widgets.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';

/// Tells attachment chips which conversation view's save session to use.
/// A null key means no session: Save to Drive UI stays hidden.
class DriveSaveScope extends InheritedWidget {
  const DriveSaveScope({super.key, required this.scopeKey, required super.child});

  final DriveSaveScopeKey? scopeKey;

  static DriveSaveScopeKey? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<DriveSaveScope>()
      ?.scopeKey;

  @override
  bool updateShouldNotify(DriveSaveScope oldWidget) =>
      scopeKey != oldWidget.scopeKey;
}
