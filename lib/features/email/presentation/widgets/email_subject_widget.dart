import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:labels/model/label.dart';
import 'package:tmail_ui_user/features/email/presentation/styles/email_subject_styles.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/label_widget.dart';
import 'package:tmail_ui_user/features/base/widget/labels/ai_action_tag_widget.dart';

typedef OnDeleteLabelAction = void Function(Label label);
typedef OnDeleteNeedsAction = void Function();

class EmailSubjectWidget extends StatefulWidget {
  final String emailSubject;
  final ImagePaths imagePaths;
  final bool isMobileResponsive;
  final List<Label>? labels;
  final bool showNeedsAction;
  final OnDeleteLabelAction? onDeleteLabelAction;
  final OnDeleteNeedsAction? onDeleteNeedsAction;

  const EmailSubjectWidget(
      {super.key,
      required this.emailSubject,
      required this.imagePaths,
      this.isMobileResponsive = false,
      this.labels,
      this.showNeedsAction = false,
      this.onDeleteLabelAction,
      this.onDeleteNeedsAction});

  @override
  State<EmailSubjectWidget> createState() => _EmailSubjectWidgetState();
}

class _EmailSubjectWidgetState extends State<EmailSubjectWidget> {
  String get _title => widget.emailSubject;

  bool get _hasLabels => (_currentLabels?.isNotEmpty == true);

  bool get _hasNeedsAction => widget.showNeedsAction;

  List<Label>? _currentLabels;

  @override
  void initState() {
    super.initState();
    _currentLabels = widget.labels;
  }

  @override
  void didUpdateWidget(covariant EmailSubjectWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.labels, oldWidget.labels)) {
      _currentLabels = widget.labels;
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = widget.isMobileResponsive
        ? EmailSubjectStyles.mobilePadding
        : EmailSubjectStyles.padding;

    if (_title.isEmpty && !_hasLabels && !_hasNeedsAction) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: padding,
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    final hasTitle = _title.isNotEmpty;
    final hasLabels = _hasLabels;
    final hasNeedsAction = _hasNeedsAction;

    if (hasTitle && !(hasLabels || hasNeedsAction)) {
      return _buildTitle();
    }

    if (!hasTitle && hasLabels && !hasNeedsAction) {
      return _buildLabels();
    }

    if (!hasTitle && !hasLabels && hasNeedsAction) {
      return _buildNeedsActionWidget(context);
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildTitle(),
        if (widget.showNeedsAction) _buildNeedsActionWidget(context),
        ..._buildLabelWidgets(),
      ],
    );
  }

  Widget _buildNeedsActionWidget(BuildContext context) {
    final canRemove = widget.onDeleteNeedsAction != null;

    return AiActionTagWidget(
      actionWidget: canRemove ? _buildRemoveNeedsActionWidget() : null,
      padding: canRemove
          ? const EdgeInsetsDirectional.only(start: 4, end: 2)
          : null,
    );
  }

  Widget _buildRemoveNeedsActionWidget() {
    return TMailButtonWidget.fromIcon(
      icon: widget.imagePaths.icDeleteSelection,
      iconSize: 8,
      iconColor: Colors.white,
      padding: const EdgeInsets.all(6),
      backgroundColor: Colors.transparent,
      onTapActionCallback: _onDeleteNeedsAction,
    );
  }

  void _onDeleteNeedsAction() {
    if (!mounted || widget.onDeleteNeedsAction == null) return;
    widget.onDeleteNeedsAction!.call();
  }

  Widget _buildTitle() {
    if (PlatformInfo.isWeb) {
      return Text(
        _title,
        style: EmailSubjectStyles.textStyle,
        maxLines: EmailSubjectStyles.maxLines,
      );
    }
    return SelectableText(
      _title,
      style: EmailSubjectStyles.textStyle,
      maxLines: EmailSubjectStyles.maxLines,
    );
  }

  Widget _buildLabels() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: _buildLabelWidgets(),
    );
  }

  List<Widget> _buildLabelWidgets() {
    return _currentLabels?.map(_buildLabelWidget).toList() ?? const [];
  }

  Widget _buildLabelWidget(Label label) {
    final canRemove = widget.onDeleteLabelAction != null &&
        !RestrictedDistribution.isRestrictedLabel(label);
    return LabelWidget(
      label: label,
      actionWidget: canRemove ? _buildRemoveLabelWidget(label) : null,
      padding: canRemove
          ? const EdgeInsetsDirectional.only(start: 4, end: 2)
          : null,
    );
  }

  Widget _buildRemoveLabelWidget(Label label) {
    return TMailButtonWidget.fromIcon(
      icon: widget.imagePaths.icDeleteSelection,
      iconSize: 8,
      iconColor: Colors.white,
      padding: const EdgeInsets.all(6),
      backgroundColor: Colors.transparent,
      onTapActionCallback: () => _onDeleteLabelAction(label),
    );
  }

  void _onDeleteLabelAction(Label labelRemoved) {
    if (!mounted || widget.onDeleteLabelAction == null) return;
    setState(() {
      _currentLabels = _currentLabels
          ?.where((label) => label.id != labelRemoved.id)
          .toList();
    });
    widget.onDeleteLabelAction!.call(labelRemoved);
  }
}
