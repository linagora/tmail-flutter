import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/utils/app_logger.dart';
import 'package:core/utils/mail/address_logging.dart';
import 'package:core/utils/mail/mail_address.dart';
import 'package:flutter/material.dart';
import 'package:get/get_utils/src/get_utils/get_utils.dart';
import 'package:dartz/dartz.dart';
import 'package:http_parser/http_parser.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/download/domain/state/download_attachment_for_web_state.dart';
import 'package:tmail_ui_user/features/download/domain/state/download_and_get_html_content_from_attachment_state.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_unsubscribe.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/main/error/capability_validator.dart';
import 'package:tmail_ui_user/main/routes/route_utils.dart';
import 'package:tmail_ui_user/main/utils/app_utils.dart';

class EmailUtils {
  static const double desktopItemMaxWidth = 260;
  static const double desktopMoreButtonMaxWidth = 150;
  static const double attachmentItemSpacing = 8;
  static const double attachmentItemHeight = 36;
  static const double attachmentIcon = 20;
  static const int maxMobileVisibleAttachments = 3;
  static const String defaultReplyPrefix = 'Re:';
  static const String defaultForwardPrefix = 'Fwd:';

  EmailUtils._();

  static String applyPrefix({
    required String subject,
    required String defaultPrefix,
    String? localizedPrefix,
  }) {
    final trimmed = subject.trim();
    final lowerSubject = trimmed.toLowerCase();

    final prefixes = <String>[
      defaultPrefix.toLowerCase(),
      if (localizedPrefix != null) localizedPrefix.toLowerCase(),
    ];

    final hasPrefix = prefixes.any(lowerSubject.startsWith);

    if (hasPrefix) {
      return subject;
    }

    final prefix = localizedPrefix ?? defaultPrefix;
    return '$prefix $subject';
  }

  static Properties getPropertiesForEmailGetMethod(Session session, AccountId accountId) {
    if (CapabilityIdentifier.jamesCalendarEvent.isSupported(session, accountId)) {
      return ThreadConstants.propertiesCalendarEvent;
    } else {
      return ThreadConstants.propertiesDefault;
    }
  }

  static Properties getPropertiesForEmailChangeMethod(Session session, AccountId accountId) {
    if (CapabilityIdentifier.jamesCalendarEvent.isSupported(session, accountId)) {
      return ThreadConstants.propertiesCalendarEvent;
    } else {
      return ThreadConstants.propertiesUpdatedDefault;
    }
  }

  static EmailUnsubscribe? parsingUnsubscribe(String listUnsubscribe) {
    if (listUnsubscribe.isEmpty) {
      return null;
    }

    final urls = _ListUnsubscribeScanner(listUnsubscribe).readUrls();
    final listMailtoLinks = urls.mailto;
    log('EmailUtils::parsingUnsubscribe: ${listMailtoLinks.length} mailto link(s)');

    final listHttpLinks = _extractHttpLinksFromListUnsubscribe(urls);
    log('EmailUtils::parsingUnsubscribe: ${listHttpLinks.length} http link(s)');

    if (listMailtoLinks.isNotEmpty || listHttpLinks.isNotEmpty) {
      return EmailUnsubscribe(
        httpLinks: listHttpLinks,
        mailtoLinks: listMailtoLinks
      );
    } else {
      return null;
    }
  }

  /// The http(s) links of the header, in order: the entries in angle brackets
  /// that are themselves an http(s) URL with a host, not any `http` text inside
  /// another entry (`<mailto:unsub-http@host>`). The bare http(s) words of the
  /// text may be anything, such as a help page, so an `<http(s)://...>` hides
  /// them, and so does a lower-case `<mailto:...>` with a valid address when it
  /// is the first mailto link, the one the app opens. No other entry does.
  /// Http(s) links inside comments never count.
  static List<String> _extractHttpLinksFromListUnsubscribe(_ListUnsubscribeUrls urls) {
    final bracketedLinks = urls.bracketed.where(_isHttpUrl).toList();
    if (bracketedLinks.isNotEmpty) return bracketedLinks;
    final bareLinks = urls.bare.where(_isHttpUrl).toList();
    return bareLinks.isEmpty || _isUsableBracketedMailto(urls) ? [] : bareLinks;
  }

  /// Whether the first mailto link, which stops at the first comma, is in angle
  /// brackets and opens the composer with valid recipients only.
  static bool _isUsableBracketedMailto(_ListUnsubscribeUrls urls) {
    final mailtoLink = urls.mailto.firstOrNull;
    final trimmedMailtoLink = mailtoLink?.trim();
    if (mailtoLink == null || !urls.bracketed.any((url) => url.split(',').first == trimmedMailtoLink)) {
      return false;
    }
    // Logs neither the link nor its addresses: this runs when a mail is
    // opened, before the user asks to unsubscribe.
    try {
      final recipients = mailtoLink.mailtoToAddresses;
      return recipients.isNotEmpty
        && recipients.every((recipient) => isValidEmail(recipient, logging: AddressLogging.disabled));
    } catch (_) {
      return false;
    }
  }

  static bool _isHttpUrl(String link) {
    final uri = Uri.tryParse(link);
    return uri != null
      && (uri.isScheme('http') || uri.isScheme('https'))
      && uri.host.isNotEmpty;
  }

  static bool checkingIfAttachmentActionIsEnabled(Either<Failure, Success>? state) {
    return state?.fold(
      (failure) {
        return failure is DownloadAttachmentForWebFailure
          || failure is DownloadAndGetHtmlContentFromAttachmentFailure;
      },
      (success) {
        return success is DownloadAttachmentForWebSuccess
          || success is DownloadAndGetHtmlContentFromAttachmentSuccess
          || success is IdleDownloadAttachmentForWeb;
      }) ?? false;
  }

  static bool isSameDomain({
    required String emailAddress,
    required String internalDomain
  }) {
    log('EmailUtils::isSameDomain: emailAddress = $emailAddress | internalDomain = $internalDomain');
    return EmailUtils.isEmailAddressValid(emailAddress) &&
      emailAddress.split('@').last.toLowerCase() == internalDomain.toLowerCase();
  }

  static bool isEmailAddressValid(String address, {AddressLogging logging = AddressLogging.enabled}) {
    try {
      MailAddress mailAddress = MailAddress.validateAddress(address, logging: logging);
      return GetUtils.isEmail(mailAddress.stripDetails().asString()) && mailAddress.asString().isNotEmpty;
    } catch(e) {
      logging.warning('EmailUtils::isEmailAddressValid: Exception = $e');
      return false;
    }
  }

  static bool isValidEmail(String address, {AddressLogging logging = AddressLogging.enabled}) {
    try {
      return isEmailAddressValid(address, logging: logging) ||
          AppUtils.isEmailLocalhost(address);
    } catch (_) {
      return false;
    }
  }

  static List<String> extractMailtoLinksFromListPost(String listPost) {
    try {
      if (listPost.trim().isEmpty) return [];

      final decodedInput = Uri.decodeComponent(listPost);

      final mailtoRegex = RegExp(r'<(mailto:[^<>]+)>');

      final matches = mailtoRegex.allMatches(decodedInput);

      if (matches.isEmpty) {
        log('EmailUtils::extractMailtoLinksFromListPost: Not found mailto link');
        return [];
      }

      return matches.map((match) => match.group(1)!).toList();
    } catch (e) {
      logWarning('EmailUtils::extractMailtoLinksFromListPost:Exception = $e');
      return [];
    }
  }

  static ({
    List<EmailAddress> toMailAddresses,
    List<EmailAddress> ccMailAddresses,
    List<EmailAddress> bccMailAddresses,
  }) extractRecipientsFromListMailtoLink(List<String> mailtoLinks) {
    try {
      log('EmailUtils::extractRecipientsFromListMailtoLink: mailtoLinks: $mailtoLinks:');
      if (mailtoLinks.isEmpty) {
        return (
          toMailAddresses: [],
          ccMailAddresses: [],
          bccMailAddresses: [],
        );
      }

      final toMailAddresses = <EmailAddress>[];
      final ccMailAddresses = <EmailAddress>[];
      final bccMailAddresses = <EmailAddress>[];

      for (var mailtoLink in mailtoLinks) {
        final recipientRecord = extractRecipientsFromMailtoLink(mailtoLink);
        toMailAddresses.addAll(recipientRecord.toMailAddresses);
        ccMailAddresses.addAll(recipientRecord.ccMailAddresses);
        bccMailAddresses.addAll(recipientRecord.bccMailAddresses);
      }

      return (
        toMailAddresses: toMailAddresses,
        ccMailAddresses: ccMailAddresses,
        bccMailAddresses: bccMailAddresses
      );
    } catch (e) {
      logWarning('EmailUtils::extractRecipientsFromListMailtoLink:Exception = $e');
      return (
        toMailAddresses: [],
        ccMailAddresses: [],
        bccMailAddresses: [],
      );
    }
  }

  static ({
    List<EmailAddress> toMailAddresses,
    List<EmailAddress> ccMailAddresses,
    List<EmailAddress> bccMailAddresses,
  }) extractRecipientsFromMailtoLink(String mailtoLink) {
    try {
      log('EmailUtils::extractRecipientsFromMailtoLink:mailtoLink: $mailtoLink:');
      if (mailtoLink.isEmpty) {
        return (
          toMailAddresses: [],
          ccMailAddresses: [],
          bccMailAddresses: [],
        );
      }

      final navigationRouter =
          RouteUtils.generateNavigationRouterFromMailtoLink(mailtoLink);
      log('EmailUtils::extractRecipientsFromMailtoLink:navigationRouter = $navigationRouter');
      return (
        toMailAddresses: navigationRouter.listEmailAddress ?? [],
        ccMailAddresses: navigationRouter.cc ?? [],
        bccMailAddresses: navigationRouter.bcc ?? [],
      );
    } catch (e) {
      logWarning('EmailUtils::extractRecipientsFromMailtoLink:Exception = $e');
      return (
        toMailAddresses: [],
        ccMailAddresses: [],
        bccMailAddresses: [],
      );
    }
  }

  static ({
    List<EmailAddress> toMailAddresses,
    List<EmailAddress> ccMailAddresses,
    List<EmailAddress> bccMailAddresses,
  }) extractRecipientsFromListPost(String listPost) {
    final mailtoLinks = extractMailtoLinksFromListPost(listPost);
    return extractRecipientsFromListMailtoLink(mailtoLinks);
  }

  static Attachment? parsingAttachmentByUri(Uri uri) {
    try {
      final blobId = uri.path;
      final queryParams = uri.queryParameters;
      final name = queryParams['name'];
      final size = queryParams['size'];
      final type = queryParams['type'];
      log('EmailUtils::parsingAttachmentByUri:blobId = $blobId | name = $name | size = $size | type = $type');
      return Attachment(
        blobId: Id(blobId),
        name: name,
        size: size?.isNotEmpty == true ? UnsignedInt(int.parse(size!)) : null,
        type: type?.isNotEmpty == true ? MediaType.parse(type!) : null,
      );
    } catch (e) {
      logWarning('EmailUtils::parsingAttachmentByUri:Exception = $e:');
      return null;
    }
  }

  static bool isReplyToListEnabled(String listPost) {
    final recipientRecord = EmailUtils.extractRecipientsFromListPost(listPost);
    return recipientRecord.toMailAddresses.isNotEmpty ||
        recipientRecord.ccMailAddresses.isNotEmpty ||
        recipientRecord.bccMailAddresses.isNotEmpty;
  }

  static List<Attachment> getAttachmentDisplayed({
    required double maxWidth,
    required List<Attachment> attachments,
    required bool isMobile,
    int maxVisibleAttachments = EmailUtils.maxMobileVisibleAttachments,
    double attachmentItemWidth = EmailUtils.desktopItemMaxWidth,
    double attachmentItemSpacing = EmailUtils.attachmentItemSpacing,
    double showMoreButtonMaxWidth = EmailUtils.desktopMoreButtonMaxWidth,
    double attachmentIcon = EmailUtils.attachmentIcon,
  }) {
    if (attachments.isEmpty) return [];

    if (isMobile) {
      return attachments.length <= maxVisibleAttachments
          ? attachments
          : attachments.sublist(0, maxVisibleAttachments);
    }

    final totalNeededWidth = attachments.length * attachmentItemWidth +
        (attachments.length - 1) * attachmentItemSpacing;
    if (totalNeededWidth <= maxWidth) {
      return attachments;
    }

    final availableWidth = maxWidth -
        showMoreButtonMaxWidth -
        attachmentIcon -
        attachmentItemSpacing * 4;

    log('EmailUtils::getAttachmentDisplayed: availableWidth = $availableWidth, maxWidth = $maxWidth, showMoreButtonMaxWidth = $showMoreButtonMaxWidth, attachmentIcon = $attachmentIcon, attachmentItemSpacing = $attachmentItemSpacing');
    double usedWidth = 0;
    int visibleCount = 0;

    for (int i = 0; i < attachments.length; i++) {
      final nextWidth =
          attachmentItemWidth + (i > 0 ? attachmentItemSpacing : 0);
      if (usedWidth + nextWidth <= availableWidth) {
        usedWidth += nextWidth;
        visibleCount++;
      } else {
        break;
      }
    }

    if (visibleCount == 0) visibleCount = 1;

    return attachments.sublist(0, visibleCount);
  }

  static double estimateTextWidth({
    required BuildContext context,
    required String text,
    TextStyle? textStyle,
    Locale? locale,
  }) {
    try {
      final textPainter = TextPainter(
        text: TextSpan(
          text: text,
          style: textStyle ?? DefaultTextStyle.of(context).style,
          locale: locale,
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();

      return textPainter.width;
    } catch (e) {
      return desktopMoreButtonMaxWidth;
    }
  }

  static String getDomainByEmailAddress(String emailAddress) {
    try {
      MailAddress mailAddress = MailAddress.validateAddress(emailAddress);
      return mailAddress.domain.asString();
    } catch (e) {
      logWarning('EmailUtils::getDomainByEmailAddress:Exception is $e');
      return '';
    }
  }
}

typedef _ListUnsubscribeUrls = ({List<String> mailto, List<String> bracketed, List<String> bare});

/// Reads the URLs of a List-Unsubscribe header (RFC 2369) from left to right,
/// in linear time: the body of each pair of angle brackets, each bare http(s)
/// URL that starts a word of the text around them, and each mailto link, in
/// angle brackets or not. Comments are skipped, whatever they hold, except when
/// they hold the only mailto links.
class _ListUnsubscribeScanner {
  _ListUnsubscribeScanner(this._header)
    : _commentEnds = _findCommentEnds(_header);

  /// The body may hold commas. It excludes `<` as well as `>`, so an unclosed
  /// `<` stops at the next `<` instead of scanning to the end of the header
  /// from every `<`, which keeps the scan linear.
  static final RegExp _bracketedUrl = RegExp(r'<([^<>]*)>');

  /// Whitespace, with the characters that `\s` leaves out: U+0085, which
  /// [String.trim] removes, and the zero-width ones.
  static const String _blank = r'\s\u0085\u200B-\u200D';

  static final RegExp _notBlank = RegExp('[^$_blank]');

  static final RegExp _bareUrl = RegExp('https?://[^,<>$_blank]+', caseSensitive: false);

  static final RegExp _bareText = RegExp('[^,<>($_blank]+');

  static const String _mailtoPrefix = 'mailto:';

  static final RegExp _mailtoLink = RegExp('$_mailtoPrefix[^>,]*');

  final String _header;
  final Map<int, int> _commentEnds;
  final List<({int start, int end})> _skippedComments = [];
  final List<String> _bracketedUrls = [];
  final List<String> _bareUrls = [];
  int _position = 0;

  _ListUnsubscribeUrls readUrls() {
    while (_position < _header.length) {
      switch (_header[_position]) {
        case '(':
          _skipComment();
        case '<':
          _readBracketedUrl();
        default:
          _readBareText();
      }
    }
    return (mailto: _readMailtoLinks(), bracketed: _bracketedUrls, bare: _bareUrls);
  }

  /// The mailto links outside comments. Those inside comments count only when
  /// there is no other, so that the mail can still be unsubscribed from.
  List<String> _readMailtoLinks() {
    final links = _readMailtoLinksOutsideComments();
    return links.isNotEmpty
      ? links
      : _mailtoLink.allMatches(_header).map((match) => match.group(0)!).toList();
  }

  /// A mailto link stops at the first `>` or `,`. One that starts in a skipped
  /// comment does not hide the one after it.
  List<String> _readMailtoLinksOutsideComments() {
    final links = <String>[];
    final comments = _skippedComments.iterator;
    var hasComment = comments.moveNext();
    var position = _header.indexOf(_mailtoPrefix);
    while (position >= 0) {
      while (hasComment && comments.current.end <= position) {
        hasComment = comments.moveNext();
      }
      final int end;
      if (hasComment && comments.current.start < position) {
        end = comments.current.end;
      } else {
        final link = _mailtoLink.matchAsPrefix(_header, position)!;
        links.add(link.group(0)!);
        end = link.end;
      }
      position = _header.indexOf(_mailtoPrefix, end);
    }
    return links;
  }

  /// Maps the index of each `(` that has its `)` to the index after that `)`.
  /// Comments may nest, and escape a character with `\`. A parenthesis inside
  /// angle brackets is part of the URL, unless a comment is already open.
  static Map<int, int> _findCommentEnds(String header) {
    final openings = <int>[];
    final ends = <int, int>{};
    for (var index = 0; index < header.length; index++) {
      switch (header[index]) {
        case '<' when openings.isEmpty:
          index = (_bracketedUrl.matchAsPrefix(header, index)?.end ?? index + 1) - 1;
        case '(':
          openings.add(index);
        case ')' when openings.isNotEmpty:
          ends[openings.removeLast()] = index + 1;
        case r'\' when openings.isNotEmpty:
          index++;
      }
    }
    return ends;
  }

  /// A `(` that is never closed is plain text, so the links after it are kept.
  void _skipComment() {
    final end = _commentEnds[_position];
    if (end != null) _skippedComments.add((start: _position, end: end));
    _position = end ?? _position + 1;
  }

  void _readBracketedUrl() {
    final match = _bracketedUrl.matchAsPrefix(_header, _position);
    if (match != null) {
      _bracketedUrls.add(_trimBlanks(match.group(1)!));
    }
    _position = match?.end ?? _position + 1;
  }

  /// Keeps the zero-width characters inside the URL: they are part of its
  /// target, such as the U+200C that Persian words hold.
  static String _trimBlanks(String text) {
    final start = text.indexOf(_notBlank);
    return start < 0 ? '' : text.substring(start, text.lastIndexOf(_notBlank) + 1);
  }

  void _readBareText() {
    final url = _bareUrl.matchAsPrefix(_header, _position);
    if (url == null) {
      _position = _bareText.matchAsPrefix(_header, _position)?.end ?? _position + 1;
      return;
    }
    final urlEnd = _findBareUrlEnd(url.end);
    _bareUrls.add(_header.substring(_position, urlEnd));
    _position = urlEnd;
  }

  /// A `(` in a bare URL belongs to it, as in `https://host/Foo_(bar)`, unless
  /// its `)` comes after [wordEnd]: then a comment starts there.
  int _findBareUrlEnd(int wordEnd) {
    for (var index = _position; index < wordEnd; index++) {
      if ((_commentEnds[index] ?? 0) > wordEnd) return index;
    }
    return wordEnd;
  }
}
