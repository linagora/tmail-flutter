import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/composer_style.dart';

class MobileRecipientRowsView extends StatelessWidget {
  final ScrollController controller;
  final ({double maxHeight, double maxWidth, double attachmentsHeight, bool isToolbarOpen}) layout;
  final Widget child;

  const MobileRecipientRowsView({
    super.key,
    required this.controller,
    required this.layout,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: ComposerStyle.getMaxHeightMobileRecipients(
          layout.maxHeight,
          maxWidth: layout.maxWidth,
          attachmentsHeight: layout.attachmentsHeight,
          isToolbarOpen: layout.isToolbarOpen,
        ),
      ),
      child: SingleChildScrollView(
        controller: controller,
        child: child,
      ),
    );
  }
}
