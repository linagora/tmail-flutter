
import 'package:core/data/model/query/query_parameter.dart';
import 'package:core/data/network/config/service_path.dart';
import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/extensions/email_id_extensions.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_capabilities.dart';
import 'package:tmail_ui_user/features/login/data/extensions/service_path_extension.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/extensions/presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/routes/mailto_address_parser.dart';
import 'package:tmail_ui_user/main/routes/navigation_router.dart';
import 'package:universal_html/html.dart' as html;

abstract class RouteUtils {

  static const String paramID = 'id';
  static const String paramType = 'type';
  static const String paramContext = 'context';
  static const String paramLabelId = 'labelId';
  static const String paramQuery = 'q';
  static const String paramRouteName = 'routeName';
  static const String paramMailtoAddress = 'mailtoAddress';
  static const String paramSubject = 'subject';
  static const String paramBody = 'body';
  static const String paramTo = 'to';
  static const String paramCc = 'cc';
  static const String paramBcc = 'bcc';
  static const String paramAccount = 'account';

  static const String mailtoPrefix = 'mailto';
  static const String uriPrefix = 'uri';
  static const String ADDRESS_SEPARATOR = ',';
  static const String INVALID_VALUE = 'invalid';

  /// An encoded query follows the domain, or `mailto:` when there is no address. Before the domain, `%3F` belongs to a folder name.
  static final RegExp _encodedMailtoQuery = RegExp(
    r'(?:^mailto:|(?:@|%40)(?:(?!%40|%3f)[^@+?])*)%3f[a-z-]+(?:=|%3d)',
    caseSensitive: false,
  );

  /// The folder names of a sub-address, which hold only escapes and characters that need none.
  static final RegExp _folderDetails = RegExp(r'\+[\w.~%-]+@');

  static final RegExp _plusBeforeAddress = RegExp(r'(^|,|%2c)\++', caseSensitive: false);

  static String get baseOriginUrl => Uri.base.origin;

  static Uri get baseUri => Uri.base;

  static String generateNavigationRoute(String route, {NavigationRouter? router}) {
    if (PlatformInfo.isWeb) {
      if (route == AppRoutes.dashboard) {
        return _createDashboardServicePath(
          route,
          router: router,
          shownDelegatedAccountId: shownDelegatedAccountId,
        ).path;
      } else if (route == AppRoutes.settings) {
        return _createSettingServicePath(route, router: router).path;
      } else {
        return _createServicePath(route).path;
      }
    } else {
      return route;
    }
  }

  static ServicePath _createDashboardServicePath(
    String route, {
    NavigationRouter? router,
    AccountId? shownDelegatedAccountId,
  }) {
    ServicePath servicePath = ServicePath(route);
    if (router != null) {
      if (router.emailId != null) {
        servicePath = servicePath.withPathParameter(router.emailId!.id.value);
      }
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramType, router.dashboardType.name),
        if (router.labelId != null)
          StringQueryParameter(paramLabelId, router.labelId!.value)
        else if (router.mailboxId != null)
          StringQueryParameter(paramContext, router.mailboxId!.id.value),
        if (router.searchQuery != null)
          StringQueryParameter(paramQuery, router.searchQuery!.value),
        ..._accountQueryParameters(shownDelegatedAccountId),
      ]);
    } else {
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramType, DashboardType.normal.name),
        ..._accountQueryParameters(shownDelegatedAccountId),
      ]);
    }
    return servicePath;
  }

  static ServicePath _createSettingServicePath(String route, {NavigationRouter? router}) {
    ServicePath servicePath = ServicePath(route);
    if (router != null && router.accountMenuItem != AccountMenuItem.none) {
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramType, router.accountMenuItem.getAliasBrowser())
      ]);
    }
    return servicePath;
  }

  static ServicePath _createEmailEMLPreviewerServicePath(
    String route, {
    String? previewId,
    AccountId? shownDelegatedAccountId,
  }) {
    ServicePath servicePath = ServicePath(route);
    if (previewId?.trim().isNotEmpty == true) {
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramID, previewId!),
        ..._accountQueryParameters(shownDelegatedAccountId),
      ]);
    }
    return servicePath;
  }

  static List<StringQueryParameter> _accountQueryParameters(AccountId? accountId) => [
    if (accountId != null) StringQueryParameter(paramAccount, accountId.id.value),
  ];

  /// Mine is never named, so a URL without `account` keeps meaning mine.
  static AccountId? get shownDelegatedAccountId {
    if (!PlatformInfo.isWeb || !Get.isRegistered<ActiveAccountSource>()) return null;
    final shown = Get.find<ActiveAccountSource>().activeAccount;
    return shown != null && ShownAccountCapabilities.of(shown).namesShownAccountInWebUrl
        ? shown.accountId
        : null;
  }

  static ServicePath _createServicePath(String route) {
    ServicePath servicePath = ServicePath(route);
    return servicePath;
  }

  static Uri createUrlWebLocationBar(String route, {NavigationRouter? router, String? previewId}) {
    if (route == AppRoutes.dashboard) {
      final servicePath = _createDashboardServicePath(
        '$baseOriginUrl$route',
        router: router,
        shownDelegatedAccountId: shownDelegatedAccountId,
      );
      return Uri.parse(servicePath.path);
    } else if (route == AppRoutes.settings) {
      final servicePath = _createSettingServicePath('$baseOriginUrl$route', router: router);
      return Uri.parse(servicePath.path);
    } else if (route == AppRoutes.emailEMLPreviewer) {
      final servicePath = _createEmailEMLPreviewerServicePath(
        '$baseOriginUrl$route',
        previewId: previewId,
        shownDelegatedAccountId: shownDelegatedAccountId,
      );
      return Uri.parse(servicePath.path);
    } else {
      final servicePath = _createServicePath('$baseOriginUrl$route');
      return Uri.parse(servicePath.path);
    }
  }

  /// Dashboard router for a mailbox or an active search. During search it drops
  /// [mailboxId] and [labelId] so the launching folder never leaks into the URL.
  static NavigationRouter dashboardRouterForMailboxOrSearch({
    required bool isSearchRunning,
    EmailId? emailId,
    PresentationMailbox? selectedMailbox,
    SearchQuery? searchQuery,
  }) {
    return NavigationRouter(
      emailId: emailId,
      mailboxId: isSearchRunning ? null : selectedMailbox?.browserRouteMailboxId,
      labelId: isSearchRunning ? null : selectedMailbox?.labelId,
      searchQuery: isSearchRunning ? searchQuery : null,
      dashboardType:
          isSearchRunning ? DashboardType.search : DashboardType.normal,
    );
  }

  static String dashboardBrowserRouteTitle({
    required bool isSearchRunning,
    EmailId? selectedEmailId,
    PresentationMailbox? selectedMailbox,
  }) {
    if (selectedEmailId != null) {
      return 'Email-${selectedEmailId.asString}';
    } else if (isSearchRunning) {
      return 'SearchEmail';
    } else {
      return selectedMailbox?.browserRouteTitle ?? '';
    }
  }

  static NavigationRouter parsingRouteParametersToNavigationRouter(
    Map<String, dynamic> parameters, {
    MailtoLinkSource source = MailtoLinkSource.recipient,
  }) {
    final idParam = parameters[paramID];
    final typeParam = parameters[paramType];
    final contextPram = parameters[paramContext];
    final labelIdPram = parameters[paramLabelId];
    final queryParam = parameters[paramQuery];
    final routeName = parameters[paramRouteName];
    final mailtoAddress = parameters[paramMailtoAddress];
    final mailtoCc = parameters[paramCc];
    final mailtoBcc = parameters[paramBcc];
    final subject = parameters[paramSubject];
    final body = parameters[paramBody];

    final emailId = idParam != null ? EmailId(Id(idParam)) : null;
    final labelId = labelIdPram != null ? Id(labelIdPram) : null;
    final mailboxId = labelId == null && contextPram != null
        ? MailboxId(Id(contextPram))
        : null;
    final searchQuery = queryParam != null ? SearchQuery(queryParam) : null;
    final dashboardType = DashboardType.values.firstWhereOrNull((type) => type.name == typeParam) ?? DashboardType.normal;
    final settingType = AccountMenuItem.values.firstWhereOrNull((type) => type.getAliasBrowser() == typeParam) ?? AccountMenuItem.none;
    List<EmailAddress>? listEmailAddress;
    List<EmailAddress>? cc;
    List<EmailAddress>? bcc;
    listEmailAddress = _emailAddressesFromMailtoAddress(mailtoAddress, source);
    cc = _emailAddressesFromMailtoAddress(mailtoCc, source);
    bcc = _emailAddressesFromMailtoAddress(mailtoBcc, source);
    log('RouteUtils::parsingRouteParametersToNavigationRouter:listEmailAddress = $listEmailAddress');
    final accountId = parseAccountId(parameters);
    // A malformed account names another mailbox than mine, so its targets are dropped like an unlisted account's.
    final isMalformedAccount = _hasAccountParameter(parameters) && accountId == null;
    return NavigationRouter(
      emailId: isMalformedAccount ? null : emailId,
      mailboxId: isMalformedAccount ? null : mailboxId,
      labelId: isMalformedAccount ? null : labelId,
      searchQuery: isMalformedAccount ? null : searchQuery,
      dashboardType: dashboardType,
      routeName: routeName,
      listEmailAddress: listEmailAddress,
      cc: cc,
      bcc: bcc,
      subject: subject,
      body: body,
      accountMenuItem: settingType,
      accountId: accountId,
    );
  }

  static bool _hasAccountParameter(Map<String, dynamic> parameters) {
    final accountParam = parameters[paramAccount];
    return accountParam is String && accountParam.isNotEmpty;
  }

  static AccountId? parseAccountId(Map<String, dynamic> parameters) {
    if (!_hasAccountParameter(parameters)) return null;
    try {
      return AccountId(Id(parameters[paramAccount] as String));
    } on ArgumentError {
      // A malformed account in a pasted URL names no account, so it lands on mine like an unlisted one.
      return null;
    }
  }

  static List<EmailAddress>? _emailAddressesFromMailtoAddress(dynamic mailtoAddress, MailtoLinkSource source) {
    if (mailtoAddress is List<String>) {
      return mailtoAddress
        .map((address) => MailtoAddressParser.toEmailAddress(address, source: source))
        .toList();
    } else if (mailtoAddress is String) {
      return [
        MailtoAddressParser.toEmailAddress(mailtoAddress, source: source)
      ];
    }
    return null;
  }

  static void replaceBrowserHistory({required String title, required Uri url}) {
    log('RouteUtils::replaceBrowserHistory(): title: $title | url: $url');
    html.window.history.replaceState(null, title, url.toString());
  }

  static Map<String, dynamic> parseMapMailtoFromUri(
    String? mailtoUri, {
    MailtoLinkSource source = MailtoLinkSource.recipient,
  }) {
    log('RouteUtils::parseMapMailtoFromUri:mailtoUri: $mailtoUri');
    final mapMailto = <String, dynamic>{
      RouteUtils.paramRouteName: AppRoutes.mailtoURL,
    };
    mailtoUri = mailtoUri == null ? null : _decodeFullyEncodedMailtoUri(mailtoUri);
    final parsedMailToUri = Uri.tryParse(mailtoUri ?? '');

    if (parsedMailToUri?.scheme == mailtoPrefix) {
      _readMailtoParameters(mapMailto, parsedMailToUri!, encodedPath: parsedMailToUri.path, source: source);
    } else if (parsedMailToUri?.path == "/$mailtoPrefix" || parsedMailToUri?.path == "/$mailtoPrefix/") {
      final innerLink = _innerMailtoLink(parsedMailToUri!);
      if (innerLink.contains('?')) {
        return parseMapMailtoFromUri(innerLink, source: source);
      }
      final innerPath = Uri.tryParse(innerLink)?.path ?? '';
      _readMailtoParameters(
        mapMailto,
        parsedMailToUri,
        encodedPath: innerPath.isEmpty ? null : innerPath,
        source: source,
      );
    } else {
      mapMailto[paramMailtoAddress] = mailtoUri?.split(ADDRESS_SEPARATOR);
    }

    if (mapMailto[paramMailtoAddress]?.length == 1) {
      mapMailto[paramMailtoAddress] = mapMailto[paramMailtoAddress].first;
    }

    log('RouteUtils::parseMapMailtoFromUri:paramMailtoAddress = ${mapMailto[paramMailtoAddress]}');
    log('RouteUtils::parseMapMailtoFromUri:paramCc = ${mapMailto[paramCc]}');
    log('RouteUtils::parseMapMailtoFromUri:paramBcc = ${mapMailto[paramBcc]}');
    log('RouteUtils::parseMapMailtoFromUri:paramSubject = ${mapMailto[paramSubject]}');
    log('RouteUtils::parseMapMailtoFromUri:paramBody = ${mapMailto[paramBody]}');

    return mapMailto;
  }

  static void _readMailtoParameters(
    Map<String, dynamic> mapMailto,
    Uri uri, {
    required String? encodedPath,
    required MailtoLinkSource source,
  }) {
    List<String> addressesOf(String? encoded) =>
        encoded == null ? [] : MailtoAddressParser.parseAddresses(encoded, source).toList();

    final to = {
      ...addressesOf(encodedPath),
      ...addressesOf(_rawAddressParameter(uri, paramTo)),
    };
    // `mailto:?to=a@b.com` has no address in its path. Alone, the blank one still opens the composer.
    if (to.length > 1) to.remove('');
    mapMailto[paramMailtoAddress] = to.toList();
    mapMailto[paramCc] = addressesOf(_rawAddressParameter(uri, paramCc)).toSet().toList();
    mapMailto[paramBcc] = addressesOf(_rawAddressParameter(uri, paramBcc)).toSet().toList();
    mapMailto[paramSubject] = uri.queryParameters[paramSubject];
    mapMailto[paramBody] = uri.queryParameters[paramBody];
  }

  /// The link held by the `uri` parameter: encoded, or as it is once Flutter rewrote the URL of the page.
  static String _innerMailtoLink(Uri uri) {
    final rawValue = _rawQueryParameter(uri, uriPrefix) ?? '';
    final decodedValue = Uri.decodeComponent(rawValue);
    final isDecoded = _isMailtoLink(rawValue) || (rawValue.contains('@') && !_isMailtoLink(decodedValue));
    var link = _decodeFullyEncodedMailtoUri(_withMailtoScheme(isDecoded ? rawValue : decodedValue));
    if (link.contains('?') && isDecoded) {
      // The parameters that follow belong to the query of the link.
      final rawLink = uri.query.substring(uri.query.indexOf(rawValue));
      link = _decodeFullyEncodedMailtoUri(_withMailtoScheme(rawLink));
    }
    // An address may hold a `#`, which would start a fragment.
    return link.replaceAll('#', '%23');
  }

  static bool _isMailtoLink(String link) => link.toLowerCase().startsWith('$mailtoPrefix:');

  /// The `uri` parameter may hold an address alone, whose `bob+x:` would read as a scheme.
  static String _withMailtoScheme(String link) => _isMailtoLink(link) ? link : '$mailtoPrefix:$link';

  /// The last value of a parameter, still encoded: [Uri.queryParameters] reads the `+` of an address as a space.
  static String? _rawQueryParameter(Uri uri, String name) {
    final prefix = '$name=';
    return uri.query
      .split('&')
      .where((parameter) => parameter.startsWith(prefix))
      .lastOrNull
      ?.substring(prefix.length);
  }

  /// A `+` before an address is the space of `a@b.com, c@d.com`, which would read as a part of `+c@d.com`.
  static String? _rawAddressParameter(Uri uri, String name) =>
      _rawQueryParameter(uri, name)?.replaceAllMapped(_plusBeforeAddress, (match) => '${match[1]}%20');

  // Only a fully encoded URI (`mailto:a%40b.com%3Fsubject=x`) is decoded here;
  // otherwise queryParameters decodes each value once (RFC 6068).
  // The path of a `mailto:` link without encoded query is decoded once, by its reader.
  static String _decodeFullyEncodedMailtoUri(String mailtoUri) {
    // A folder name may itself read as a domain and a query: `Why@team?subject=x`.
    final hasEncodedQuery = _encodedMailtoQuery.hasMatch(mailtoUri.replaceAll(_folderDetails, '@'));
    final isPlainMailtoLink = _isMailtoLink(mailtoUri) && !hasEncodedQuery;
    return mailtoUri.contains('?') || isPlainMailtoLink ? mailtoUri : Uri.decodeFull(mailtoUri);
  }

  static NavigationRouter generateNavigationRouterFromMailtoLink(
    String mailtoLink, {
    MailtoLinkSource source = MailtoLinkSource.recipient,
  }) {
    final mailtoMap = parseMapMailtoFromUri(mailtoLink, source: source);
    final navigationRouter = parsingRouteParametersToNavigationRouter(mailtoMap, source: source);
    log('RouteUtils::generateNavigationRouterFromMailtoLink:navigationRouter: $navigationRouter');
    return navigationRouter;
  }

  static bool canOpenComposerFromNavigationRouter(NavigationRouter navigationRouter) {
    return navigationRouter.listEmailAddress?.isNotEmpty == true
      || navigationRouter.cc?.isNotEmpty == true
      || navigationRouter.bcc?.isNotEmpty == true
      || navigationRouter.subject?.isNotEmpty == true
      || navigationRouter.body?.isNotEmpty == true;
  }

  static String get emailEMLPreviewerRoutePath =>
      _createEmailEMLPreviewerServicePath('$baseOriginUrl${AppRoutes.emailEMLPreviewer}').path;

  static String generateMailtoLink(String mailAddress) {
    return '$baseOriginUrl${composerRouteOf('$mailtoPrefix:$mailAddress')}';
  }

  /// The route that opens the composer for a `mailto:` link. The link has to be encoded:
  /// Flutter rewrites the URL of the page, which turns the `%20` of a raw link into a `+`.
  static String composerRouteOf(String mailtoLink) =>
      '/$mailtoPrefix/?$uriPrefix=${Uri.encodeComponent(mailtoLink)}';

  static String? getRootDomain({String? hostname}) {
    final host = hostname ?? html.window.location.hostname;

    if (host == null || host.isEmpty) {
      return null;
    }

    final parts = host.split('.');

    if (parts.length >= 2) {
      return '${parts[parts.length - 2]}.${parts.last}';
    }

    return host;
  }
}
