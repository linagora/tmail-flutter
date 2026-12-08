
import 'dart:convert';

import 'package:contact/contact/model/autocomplete_capability.dart';
import 'package:contact/contact/model/capability_contact.dart';
import 'package:core/presentation/extensions/uri_extension.dart';
import 'package:core/utils/app_logger.dart';
import 'package:jmap_dart_client/http/converter/state_converter.dart';
import 'package:jmap_dart_client/http/converter/user_name_converter.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_properties.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:labels/model/labels_capability.dart';
import 'package:labels/utils/labels_constants.dart';
import 'package:model/ai/ai_capabilities.dart';
import 'package:model/download_all/download_all_capability.dart';
import 'package:model/mailbox/mailbox_constants.dart';
import 'package:model/model.dart';
import 'package:model/upload/upload_from_url_capability.dart';
import 'package:scribe/scribe/ai/presentation/model/ai_capability.dart';
import 'package:server_settings/server_settings/capability_server_settings.dart';
import 'package:tmail_ui_user/features/home/data/model/session_hive_obj.dart';
import 'package:tmail_ui_user/features/home/domain/converter/session_account_converter.dart';
import 'package:tmail_ui_user/features/home/domain/converter/session_capabilities_converter.dart';
import 'package:tmail_ui_user/features/home/domain/converter/session_primary_account_converter.dart';
import 'package:tmail_ui_user/main/error/capability_validator.dart';
import 'package:uri/uri.dart';

extension SessionExtensions on Session {
  static final CapabilityIdentifier linagoraContactSupportCapability = CapabilityIdentifier(Uri.parse('com:linagora:params:jmap:contact:support'));
  static final CapabilityIdentifier linagoraDownloadAllCapability = CapabilityIdentifier(Uri.parse('com:linagora:params:downloadAll'));
  static final CapabilityIdentifier linagoraSaaSCapability = CapabilityIdentifier(Uri.parse('com:linagora:params:saas'));
  static final CapabilityIdentifier linagoraUploadFromUrlCapability = CapabilityIdentifier(Uri.parse('com:linagora:params:jmap:upload:from-url'));
  static final CapabilityIdentifier linagoraUnauthenticatedBlobAccessCapability = CapabilityIdentifier(Uri.parse('com:linagora:params:jmap:unauthenticated:blob:access'));

  static final Map<CapabilityIdentifier, CapabilityProperties Function(Map<String, dynamic>)> customMapCapabilitiesConverter = {
    linagoraContactSupportCapability: ContactSupportCapability.deserialize,
    tmailContactCapabilityIdentifier: AutocompleteCapability.deserialize,
    linagoraDownloadAllCapability: DownloadAllCapability.deserialize,
    capabilityServerSettings: SettingsCapability.deserialize,
    linagoraSaaSCapability: SaaSAccountCapability.deserialize,
    linagoraUploadFromUrlCapability: UploadFromUrlCapability.deserialize,
    linagoraUnauthenticatedBlobAccessCapability: UnauthenticatedBlobAccessCapability.deserialize,
    AiCapabilities.aiCapability: AICapability.fromJson,
    LabelsConstants.labelsCapability: LabelsCapability.fromJson,
  };

  Map<String, dynamic> toJson() {
    final val = <String, dynamic>{};

    void writeNotNull(String key, dynamic value) {
      if (value != null) {
        val[key] = value;
      }
    }

    writeNotNull('capabilities', capabilities.map((key, value) =>  SessionCapabilitiesConverter().convertToMapEntry(key, value)));
    writeNotNull('accounts', accounts.map((key, value) => SessionAccountConverter().convertToMapEntry(key, value)));
    writeNotNull('primaryAccounts', primaryAccounts.map((key, value) => SessionPrimaryAccountConverter().convertToMapEntry(key, value)));
    writeNotNull('username', const UserNameConverter().toJson(username));
    writeNotNull('apiUrl', apiUrl.toString());
    writeNotNull('downloadUrl', downloadUrl.toString());
    writeNotNull('uploadUrl', uploadUrl.toString());
    writeNotNull('eventSourceUrl', eventSourceUrl.toString());
    writeNotNull('state', const StateConverter().toJson(state));

    return val;
  }

  SessionHiveObj toHiveObj() => SessionHiveObj(value: jsonEncode(toJson()));

  String getQualifiedApiUrl({String? baseUrl}) {
    if (baseUrl != null) {
      return apiUrl.toQualifiedUrl(baseUrl: Uri.parse(baseUrl)).toString();
    } else {
      return apiUrl.toString();
    }
  }

  String get internalDomain {
    try {
      return getOwnEmailAddressOrEmpty().split('@').last;
    } catch (e) {
      logWarning('SessionExtensions::internalDomain: Exception: $e');
      return '';
    }
  }

  /// TMail contact bindings are registered once for my own account, so a caller checks the
  /// account it queries before using them.
  bool supportsTMailContactAutocomplete(AccountId? accountId) =>
      accountId != null && tmailContactCapabilityIdentifier.isSupported(this, accountId);

  UnsignedInt? getMinInputLengthAutocomplete(AccountId accountId) {
    try {
      final autocompleteCapability = getCapabilityProperties<AutocompleteCapability>(
        accountId,
        tmailContactCapabilityIdentifier);
      final minInputLength = autocompleteCapability?.minInputLength;
      log('SessionExtensions::getMinInputLengthAutocomplete:minInputLength = $minInputLength');
      return minInputLength;
    } catch (e) {
      logWarning('SessionExtensions::getMinInputLengthAutocomplete():[Exception] $e');
      return null;
    }
  }

  ContactSupportCapability? getContactSupportCapability(AccountId accountId) {
    try {
      if (!linagoraContactSupportCapability.isSupported(this, accountId)) {
        return null;
      }

      final contactSupportCapability = getCapabilityProperties<ContactSupportCapability>(
        accountId,
        linagoraContactSupportCapability,
      );
      log('SessionExtensions::getContactSupportCapability:contactSupportCapability = $contactSupportCapability');
      return contactSupportCapability;
    } catch (e) {
      logWarning('SessionExtensions::getContactSupportCapability():[Exception] $e');
      return null;
    }
  }

  bool isDownloadAllSupported(AccountId? accountId) {
    if (accountId == null) return false;
    final isSupported = linagoraDownloadAllCapability.isSupported(this, accountId);
    if (!isSupported) return false;

    final downloadAllCapability = getDownloadAllCapability(accountId);
    return downloadAllCapability?.endpoint?.isNotEmpty ?? false;
  }

  DownloadAllCapability? getDownloadAllCapability(AccountId? accountId) =>
      _getSupportedCapability<DownloadAllCapability>(
        accountId,
        linagoraDownloadAllCapability,
      );

  bool isUploadFromUrlSupported(AccountId? accountId, {required String jmapUrl}) {
    return getUploadFromUrlUri(accountId, jmapUrl: jmapUrl) != null;
  }

  UploadFromUrlCapability? getUploadFromUrlCapability(AccountId? accountId) =>
      _getSupportedCapability<UploadFromUrlCapability>(
        accountId,
        linagoraUploadFromUrlCapability,
      );

  // Shared by capability getters that gate on accountId + isSupported before reading properties.
  T? _getSupportedCapability<T extends CapabilityProperties>(
    AccountId? accountId,
    CapabilityIdentifier identifier,
  ) {
    if (accountId == null) return null;

    if (!identifier.isSupported(this, accountId)) {
      return null;
    }

    return getCapabilityProperties<T>(accountId, identifier);
  }

  /// Resolves the advertised upload-from-url endpoint for [accountId], or null when unavailable.
  Uri? getUploadFromUrlUri(AccountId? accountId, {required String jmapUrl}) {
    if (accountId == null) return null;

    final advertisedUrl = getUploadFromUrlCapability(accountId)?.uploadUrl;
    if (advertisedUrl == null) return null;

    if (!advertisedUrl.hasOrigin && advertisedUrl.host.isNotEmpty) {
      // Scheme-relative URL ("//host/..."): reject instead of silently gluing it onto jmapUrl.
      return null;
    }

    try {
      final qualifiedUrl = advertisedUrl.toQualifiedUrl(baseUrl: Uri.parse(jmapUrl));

      final normalizedUrl = qualifiedUrl.normalizePathSlashes();
      // Only unescape the {accountId} delimiters; decoding the whole URI would drop the query string.
      final uriTemplate = UriTemplate(
        normalizedUrl.toString().replaceAll('%7B', '{').replaceAll('%7D', '}'),
      );
      return Uri.parse(uriTemplate.expand({'accountId': accountId.id.value}));
    } catch (e) {
      logWarning('SessionExtensions::getUploadFromUrlUri: failed to build upload uri');
      return null;
    }
  }

  bool isSubAddressingSupported(AccountId? accountId) {
    try {
      if (accountId == null) {
        return false;
      }

      if (!CapabilityIdentifier.jmapTeamMailboxes.isSupported(this, accountId)) {
        return false;
      }

      final capability = getCapabilityProperties(
        accountId,
        CapabilityIdentifier.jmapTeamMailboxes,
      );

      final props = capability?.props[0] as Map<String, dynamic>?;
      return props?[subaddressingSupported] ?? false;
    } catch (e) {
      logWarning('SessionExtensions::isSubAddressingSupported:Exception = $e');
      return false;
    }
  }

  bool isLanguageReadOnly(AccountId accountId) {
    final settingsCapability = getCapabilityProperties<SettingsCapability>(
      accountId,
      capabilityServerSettings,
    );
    return settingsCapability?.readOnlyProperties?.contains('language') == true;
  }

  SaaSAccountCapability? getSaaSAccountCapability(AccountId accountId) {
    try {
      if (!linagoraSaaSCapability.isSupported(this, accountId)) {
        return null;
      }

      final saaSAccountCapability = getCapabilityProperties<SaaSAccountCapability>(
        accountId,
        linagoraSaaSCapability,
      );
      log('SessionExtensions::getSaaSAccountCapability:saaSAccountCapability = $saaSAccountCapability');
      return saaSAccountCapability;
    } catch (e) {
      logWarning('SessionExtensions::getSaaSAccountCapability():[Exception] $e');
      return null;
    }
  }

  /// True unless the SaaS capability says the domain awaits DNS validation.
  bool isMailDnsConfigurationValidated(AccountId accountId) =>
      getSaaSAccountCapability(accountId)?.mailDnsConfigurationValidated ??
      true;

  AICapability? getAICapability(AccountId accountId) {
    try {
      if (!AiCapabilities.aiCapability.isSupported(this, accountId)) {
        return null;
      }

      final aiCapability = getCapabilityProperties<AICapability>(
        accountId,
        AiCapabilities.aiCapability,
      );
      log('SessionExtensions::getAICapability:aiCapability = $aiCapability');
      return aiCapability;
    } catch (e, st) {
      logWarning('SessionExtensions::getAICapability():[Exception] ${e.runtimeType}\n$st');
      return null;
    }
  }

  LabelsCapability? getLabelsCapability(AccountId accountId) {
    try {
      if (!LabelsConstants.labelsCapability.isSupported(this, accountId)) {
        return null;
      }

      final labelsCapability = getCapabilityProperties<LabelsCapability>(
        accountId,
        LabelsConstants.labelsCapability,
      );
      log('SessionExtensions::getLabelsCapability:labelsCapability = $labelsCapability');
      return labelsCapability;
    } catch (e) {
      logWarning('SessionExtensions::getLabelsCapability():[Exception] $e');
      return null;
    }
  }
}