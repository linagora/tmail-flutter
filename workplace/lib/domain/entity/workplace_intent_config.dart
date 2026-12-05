import 'package:equatable/equatable.dart';

import 'workplace_action_config.dart';
import 'workplace_theme.dart';

/// What a Drive intent asks for; one subtype per intent action.
sealed class WorkplaceIntentConfig with EquatableMixin {
  const WorkplaceIntentConfig();
}

/// The picker shape a PICK intent asks Drive for: which actions to offer and
/// how to render them.
final class WorkplacePickIntentConfig extends WorkplaceIntentConfig {
  final WorkplaceActionConfig addAsLink;

  /// Null hides the attachment button.
  final WorkplaceActionConfig? addAsAttachment;
  final WorkplaceTheme theme;

  const WorkplacePickIntentConfig({
    required this.addAsLink,
    this.addAsAttachment,
    required this.theme,
  });

  @override
  List<Object?> get props => [addAsLink, addAsAttachment, theme];
}
