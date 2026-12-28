import 'package:core/utils/mail/address_logging.dart';
import 'package:equatable/equatable.dart';

class Domain with EquatableMixin {
  static final RegExp _dashMatcher = RegExp(r'[-_]');
  static final RegExp _digitMatcher = RegExp(r'\d');
  static final RegExp _partCharMatcher = RegExp(r'[A-Za-z0-9_\-.]');

  static final Domain localhost = Domain.of('localhost');
  static const int maximumDomainLength = 253;

  static String _removeBrackets(String domainName) {
    if (!(domainName.startsWith('[') && domainName.endsWith(']'))) {
      return domainName;
    }
    return domainName.substring(1, domainName.length - 1);
  }

  static bool _allCharactersMatchRegex(String input, RegExp regex) {
    for (int i = 0; i < input.length; i++) {
      if (!regex.hasMatch(input[i])) {
        return false;
      }
    }
    return true;
  }

  /// Validates with real checks rather than asserts, so release and web
  /// builds reject the same domains as debug builds.
  ///
  /// Throws [ArgumentError] when [domain] is not a valid domain.
  /// [logging] is disabled where [domain] must not reach the logs.
  static Domain of(String? domain, {AddressLogging logging = AddressLogging.enabled}) {
    _check(domain != null, 'Domain can not be null');
    _check(domain!.isNotEmpty, 'Domain can not be empty');
    _check(domain.length <= maximumDomainLength, 'Domain name length should not exceed $maximumDomainLength characters');

    String domainWithoutBrackets = _removeBrackets(domain);
    _check(_allCharactersMatchRegex(domainWithoutBrackets, _partCharMatcher), 'Domain parts ASCII chars must be a-z A-Z 0-9 - or _');

    int pos = 0;
    int nextDot = domainWithoutBrackets.indexOf('.');

    while (nextDot > -1) {
      if (pos + 1 > domainWithoutBrackets.length) {
        throw ArgumentError('Last domain part should not be empty');
      }
      _checkValidPart(domainWithoutBrackets, pos, nextDot);
      pos = nextDot + 1;
      nextDot = domainWithoutBrackets.indexOf('.', pos);
    }
    _checkValidPart(domainWithoutBrackets, pos, domainWithoutBrackets.length);
    _checkValidLastPart(domainWithoutBrackets, pos, logging);

    return Domain._(domainWithoutBrackets);
  }

  static void _check(bool condition, String message) {
    if (!condition) {
      throw ArgumentError(message);
    }
  }

  static void _checkValidPart(String domainPart, int begin, int end) {
    _check(begin != end, "Domain part should not be empty");
    _check(!_dashMatcher.hasMatch(domainPart[begin]), "Domain part should not start with '-' or '_'");
    _check(!_dashMatcher.hasMatch(domainPart[end - 1]), "Domain part should not end with '-' or '_'");
    _check(end - begin <= 63, "Domain part should not exceed 63 characters");
  }

  static void _checkValidLastPart(String domainPart, int pos, AddressLogging logging) {
    bool onlyDigits = _digitMatcher.hasMatch(domainPart[pos]);
    bool invalid = onlyDigits && !_validIPAddress(domainPart, logging);
    _check(!invalid, "The last domain part must not start with 0-9");
  }

  /// Uses [Uri.parseIPv4Address] because `InternetAddress` from `dart:io`
  /// is not supported on web.
  static bool _validIPAddress(String value, AddressLogging logging) {
    try {
      Uri.parseIPv4Address(value);
      return true;
    } on FormatException catch (e) {
      logging.warning('Domain::validIPAddress: Exception = $e');
      return false;
    }
  }

  final String domainName;
  final String normalizedDomainName;

  Domain._(this.domainName) : normalizedDomainName = _removeBrackets(domainName.toLowerCase());

  String name() => domainName;

  String asString() => normalizedDomainName;

  @override
  bool operator ==(Object other) {
    if (other is Domain) {
      return normalizedDomainName == other.normalizedDomainName;
    }
    return false;
  }

  @override
  int get hashCode {
    return normalizedDomainName.hashCode;
  }

  @override
  String toString() {
    return "Domain : $domainName";
  }

  @override
  List<Object?> get props => [domainName];
}