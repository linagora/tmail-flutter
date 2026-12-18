import 'dart:async';

import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/views/dialog/confirmation_dialog_builder.dart';
import 'package:core/presentation/views/dialog/edit_text_dialog_builder.dart';
import 'package:core/utils/app_logger.dart';
import 'package:dartz/dartz.dart' as dartz;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:model/download/download_task_id.dart';
import 'package:model/email/attachment.dart';
import 'package:pdfrx/pdfrx.dart' show PdfPasswordException;
import 'package:tmail_ui_user/features/download/domain/exceptions/download_attachment_exceptions.dart';
import 'package:tmail_ui_user/features/download/domain/state/download_attachment_for_web_state.dart';
import 'package:tmail_ui_user/features/download/domain/usecase/download_attachment_for_web_interactor.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/pdf_viewer/password_aware_pdf_previewer.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/pdf_viewer/pdf_link_tap_handler.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/main/utils/app_utils.dart';
import 'package:twake_previewer_flutter/core/previewer_options/options/loading_options.dart';
import 'package:twake_previewer_flutter/core/previewer_options/options/previewer_state.dart';
import 'package:twake_previewer_flutter/core/previewer_options/options/top_bar_options.dart';
import 'package:twake_previewer_flutter/core/previewer_options/previewer_options.dart';

typedef DownloadPDFFileAction = Function(Uint8List bytes, String fileName);
typedef PrintPDFFileAction = Function(Uint8List bytes, String fileName);
typedef WatchIsPrintable = bool Function(WidgetRef ref);

class PDFViewer extends ConsumerStatefulWidget {
  final Attachment attachment;
  final AccountId accountId;
  final String downloadUrl;
  final ImagePaths imagePaths;
  final DownloadPDFFileAction? downloadAction;
  final PrintPDFFileAction? printAction;
  final OpenMailtoLinkAction? mailtoAction;
  /// Watched while the preview is open, so Print follows a change of what it reads. Printable when null.
  final WatchIsPrintable? watchIsPrintable;

  const PDFViewer({
    super.key,
    required this.attachment,
    required this.accountId,
    required this.downloadUrl,
    required this.imagePaths,
    this.downloadAction,
    this.printAction,
    this.mailtoAction,
    this.watchIsPrintable,
  });

  @override
  ConsumerState<PDFViewer> createState() => _PDFViewerState();
}

class _PDFViewerState extends ConsumerState<PDFViewer> {
  late DownloadAttachmentForWebInteractor? _downloadAttachmentForWebInteractor;
  late StreamController<dartz.Either<Failure, Success>> _downloadAttachmentStreamController;
  late StreamSubscription<dartz.Either<Failure, Success>> _downloadAttachmentStreamSubscription;

  StreamSubscription<dartz.Either<Failure, Success>>? _downloadInteractorStreamSubscription;
  CancelToken? _downloadAttachmentCancelToken;

  final ValueNotifier<Object?> _pdfViewStateNotifier = ValueNotifier<Object?>(null);

  final DeviceInfoPlugin _deviceInfoPlugin = Get.find<DeviceInfoPlugin>();

  int _passwordRequestCount = 0;

  @override
  void initState() {
    super.initState();
    _initialStreamListener();
    _downloadAttachmentAction();
  }
  
  void _initialStreamListener() {
    _downloadAttachmentStreamController = StreamController<dartz.Either<Failure, Success>>.broadcast();
    
    _downloadAttachmentStreamSubscription = _downloadAttachmentStreamController.stream.listen((viewState) {
      viewState.fold(
        (failure) => _pdfViewStateNotifier.value = failure,
        (success) => _pdfViewStateNotifier.value = success
      );
    });
  }
  
  void _downloadAttachmentAction() {
    _downloadAttachmentForWebInteractor = getBinding<DownloadAttachmentForWebInteractor>();

    if (_downloadAttachmentForWebInteractor == null) {
      _pdfViewStateNotifier.value = DownloadAttachmentForWebFailure(exception: DownloadAttachmentInteractorIsNull());
      return;
    }

    _downloadAttachmentCancelToken = CancelToken();
    _downloadInteractorStreamSubscription = _downloadAttachmentForWebInteractor!.execute(
      DownloadTaskId(widget.attachment.blobId!.value),
      widget.attachment, 
      widget.accountId,
      widget.downloadUrl,
      onReceiveController: _downloadAttachmentStreamController,
      cancelToken: _downloadAttachmentCancelToken
    ).listen((viewState) {
      viewState.fold(
        (failure) => _pdfViewStateNotifier.value = failure,
        (success) => _pdfViewStateNotifier.value = success
      );
    });
  }

  bool _canPrint(Uint8List? bytes, BrowserName? browserName, {required bool isPrintable}) =>
      isPrintable &&
      widget.printAction != null &&
      bytes != null &&
      browserName != null &&
      isBrowserSupportedPrinting(browserName);

  bool isBrowserSupportedPrinting(BrowserName browserName) => !(browserName == BrowserName.edge
    || browserName == BrowserName.firefox
    || browserName == BrowserName.safari);

  @override
  void dispose() {
    _pdfViewStateNotifier.dispose();
    _downloadAttachmentStreamSubscription.cancel();
    _downloadAttachmentStreamController.close();
    _downloadInteractorStreamSubscription?.cancel();
    _downloadInteractorStreamSubscription = null;
    _downloadAttachmentCancelToken = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPrintable = widget.watchIsPrintable?.call(ref) ?? true;
    return FutureBuilder(
      future: _deviceInfoPlugin.deviceInfo,
      builder: (context, deviceInfo) {
        BrowserName? browserName;
        if (deviceInfo.hasData && deviceInfo.data is WebBrowserInfo) {
          browserName = (deviceInfo.data as WebBrowserInfo).browserName;
        }

        return ValueListenableBuilder(
          valueListenable: _pdfViewStateNotifier,
          builder: (context, viewState, child) {
            final appLocalizations = AppLocalizations.of(context);
            final previewerState = switch (viewState) {
              DownloadAttachmentForWebSuccess() => PreviewerState.success,
              DownloadAttachmentForWebFailure() => PreviewerState.failure,
              DownloadingAttachmentForWeb() => PreviewerState.loading,
              _ => PreviewerState.idle,
            };
        
            final bytes = switch (viewState) {
              DownloadAttachmentForWebSuccess(bytes: final bytes) => bytes,
              _ => null,
            };
        
            final downloadProgress = switch (viewState) {
              DownloadingAttachmentForWeb(progress: final progress) => progress / 100,
              _ => 0.0,
            };
        
            final progressText = switch (viewState) {
              DownloadingAttachmentForWeb(progress: final progress) => '${progress.round()}%',
              _ => '',
            };
        
            final title = switch (viewState) {
              DownloadAttachmentForWebSuccess(attachment: final attachment) => attachment.generateFileName(),
              _ => '',
            };
            
            return PasswordAwarePdfPreviewer(
              bytes: Uint8List.fromList(bytes ?? []),
              passwordProvider: _requestPdfPassword,
              previewerOptions: PreviewerOptions(
                previewerState: previewerState,
                onError: (error) {
                  logWarning('_PDFViewerState::build:openData:onError:: $error');
                  _pdfViewStateNotifier.value = DownloadAttachmentForWebFailure(exception: error);
                },
                errorMessage: appLocalizations.noPreviewAvailable,
              ),
              errorBannerBuilder: (_, error, _, _) {
                return ConfirmationDialogBuilder(
                  imagePath: widget.imagePaths,
                  title: appLocalizations.cannotPreviewPdf,
                  textContent: error is PdfPasswordException
                    ? appLocalizations.pdfPasswordNotProvided
                    : error.toString(),
                  confirmText: appLocalizations.close,
                  onConfirmButtonAction: popBack,
                );
              },
              loadingOptions: LoadingOptions(
                progress: downloadProgress,
                progressColor: AppColor.primaryColor,
                text: progressText,
              ),
              onTapOutside: _closeView,
              onLinkTap: _onLinkTap,
              topBarOptions: TopBarOptions(
                title: title,
                onDownload: bytes != null 
                  ? () => widget.downloadAction?.call(bytes, title)
                  : null,
                onPrint: _canPrint(bytes, browserName, isPrintable: isPrintable)
                  ? () => widget.printAction?.call(bytes!, title)
                  : null,
                onClose: _closeView,
              ),
            );
          },
        );
      }
    );
  }

  void _onLinkTap(Uri uri) {
    final mailtoAction = widget.mailtoAction;
    PdfLinkTapHandler(
      launchLinkAction: AppUtils.launchLink,
      mailtoAction: mailtoAction == null
        ? null
        : (mailtoUri) {
            _closeView();
            mailtoAction(mailtoUri);
          },
    ).handle(uri);
  }

  /// Called by pdfrx after the empty password failed, then again after each
  /// wrong password. Returning null (dialog cancelled) aborts the opening.
  Future<String?> _requestPdfPassword() async {
    if (!mounted) return null;

    final appLocalizations = AppLocalizations.of(context);
    final isRetry = _passwordRequestCount++ > 0;

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => EditTextDialogBuilder(
        title: appLocalizations.pdfPasswordRequired,
        value: '',
        obscureText: true,
        initialError: isRetry ? appLocalizations.incorrectPdfPassword : null,
        positiveText: appLocalizations.open,
        negativeText: appLocalizations.cancel,
        onPositiveButtonAction: (password) => Navigator.of(dialogContext).pop(password),
        onNegativeButtonAction: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  void _closeView() {
    _downloadAttachmentCancelToken?.cancel();
    Navigator.maybeOf(context)?.pop();
  }
}
