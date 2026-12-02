import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';
import 'package:workplace/l10n/workplace_localizations.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_intent_outcome.dart';
import 'package:workplace/presentation/model/drive_pick_documents.dart';
import 'package:workplace/presentation/model/drive_pick_state.dart';
import 'package:workplace/presentation/model/drive_picker_session.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';

typedef OnPickDriveCallback = Future<void> Function(DrivePickState state);

typedef FetchDriveIntentCallback =
    Future<WorkplaceIntent> Function({
      required WorkplaceFilePickerConfigRequest filePickerConfig,
    });

/// Shared state logic for widgets that open [DriveIntentWebViewModal].
///
/// Consumers must provide [pickerFetchIntent] and [pickerOnCallback], then
/// call [onPickerTap] from their tap handler.
mixin DrivePickerStateMixin<T extends StatefulWidget> on State<T> {
  DrivePickerSession get session;

  DriveIntentImageAssets get driveIntentImageAssets;

  OnPickDriveCallback? get pickerOnCallback => null;

  bool _modalOpen = false;

  Future<void> onPickerTap() async {
    if (_modalOpen) return;
    _modalOpen = true;
    final ({DriveIntentOutcome? outcome, String? failingMessage}) pick;
    try {
      pick = await _openPicker();
    } finally {
      // Guard covers the modal only: the consumer callback can run long (uploads).
      _modalOpen = false;
    }
    await _handleOutcome(pick.outcome, pick.failingMessage);
  }

  /// Runs the modal phase, never throwing: every failure comes back as an
  /// outcome so the caller can release the guard before dispatching it.
  Future<({DriveIntentOutcome? outcome, String? failingMessage})>
      _openPicker() async {
    // Kept outside the try so a failure after localization still toasts it.
    String? failingMessage;
    try {
      if (!mounted) {
        // Message needs the disposed context, so report without one and let
        // the toast fall back to its generic failure text.
        logError('DrivePickerStateMixin::onPickerTap: state disposed before opening modal');
        return (
          outcome: DriveIntentOutcomeFailed(
            StateError('drive picker state disposed before modal'),
          ),
          failingMessage: null,
        );
      }
      final l10n = AppLocalizations.of(context)!;
      // Captured up front: the caller may pop this context (e.g. a context
      // menu tile) before the intent future settles, disposing this state.
      failingMessage = l10n.attachFromDriveFailingMessage;
      final snapshot = DrivePickerSessionResolver(session).resolve();
      final addAsAttachmentTitle =
          snapshot.uploadFromUrlSupported ? l10n.addAsAttachment : null;
      final theme = _resolveWorkplaceTheme(context);
      final filePickerConfig = WorkplaceFilePickerConfigRequest(
        sharingLink: WorkplaceActionConfigRequest(label: l10n.addAsLink),
        downloadLink: addAsAttachmentTitle == null
            ? null
            : WorkplaceActionConfigRequest(
                label: addAsAttachmentTitle,
                maxFileSize: snapshot.maxAttachmentSizeBytes,
                // What is left after the composer's existing attachments, so
                // the picker can't offer bytes the send guard would reject.
                availableSize: snapshot.remainingAttachmentCapacityBytes ??
                    snapshot.maxAttachmentSizeBytes,
              ),
        theme: WorkplaceThemeConfigRequest.fromEntity(theme),
      );
      try {
        return (
          outcome: await openDrivePickerModal(filePickerConfig),
          failingMessage: failingMessage,
        );
      } catch (e, s) {
        logError(
          'DrivePickerStateMixin::onPickerTap: modal failed',
          exception: e,
          stackTrace: s,
        );
        return (
          outcome: DriveIntentOutcomeFailed(e),
          failingMessage: failingMessage,
        );
      }
    } catch (e, s) {
      // Configuring the picker runs outside the modal's error boundary, so a
      // throw here would leave the tap silently doing nothing.
      logError(
        'DrivePickerStateMixin::onPickerTap: picker configuration failed',
        exception: e,
        stackTrace: s,
      );
      return (
        outcome: DriveIntentOutcomeFailed(e),
        failingMessage: failingMessage,
      );
    }
  }

  /// Overridable seam so tests can stub the modal instead of pumping a real
  /// WebView/iframe.
  @protected
  Future<DriveIntentOutcome?> openDrivePickerModal(
    WorkplaceFilePickerConfigRequest filePickerConfig,
  ) {
    return showDialog<DriveIntentOutcome>(
      context: context,
      useSafeArea: false,
      barrierDismissible: false,
      builder: (_) => DriveIntentWebViewModal(
        // Must stay lazy so the modal subscribes to failures before the
        // token exchange or intent request starts.
        intentLoader: () => session.onFetchIntent(
          filePickerConfig: filePickerConfig,
        ),
        intentData: filePickerConfig.toJson(),
        imageAssets: driveIntentImageAssets,
      ),
    );
  }

  Future<void> _handleOutcome(
    DriveIntentOutcome? outcome,
    String? failingMessage,
  ) async {
    switch (outcome) {
      case DriveIntentOutcomeDone(:final document):
        await _dispatch(_pickStateOf(document, failingMessage));
      case DriveIntentOutcomeFailed(:final error):
        // Already reported to Sentry at the failing stage (modal mixin or the
        // catch above) — only dispatch the UI failure callback here.
        await _dispatch(DrivePickFailure(error, message: failingMessage));
      case DriveIntentOutcomeCancelled():
      case null:
        break;
    }
  }

  /// A `done` payload that is not a document list means the Drive page broke
  /// the protocol: it is a failure, not an empty pick.
  DrivePickState _pickStateOf(Object? document, String? failingMessage) {
    try {
      return DrivePickResult(parseDrivePickDocuments(document));
    } on FormatException catch (e, s) {
      logError(
        'DrivePickerStateMixin::_pickStateOf: malformed done payload',
        exception: e,
        stackTrace: s,
      );
      return DrivePickFailure(e, message: failingMessage);
    }
  }

  /// Awaited so a throw in the consumer's handler is caught here instead of
  /// escaping as an unhandled zone error.
  Future<void> _dispatch(DrivePickState state) async {
    try {
      await pickerOnCallback?.call(state);
    } catch (e, s) {
      logError(
        'DrivePickerStateMixin::_dispatch: pick callback failed',
        exception: e,
        stackTrace: s,
      );
    }
  }

  WorkplaceTheme _resolveWorkplaceTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? WorkplaceTheme.dark
        : WorkplaceTheme.light;
}
