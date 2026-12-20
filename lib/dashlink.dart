import 'package:flutter/services.dart';

/// Resolved Dynamic Link. Mirrors the native [PendingDynamicLink] payload.
///
/// Fields added in 1.1.0 ([utmTerm], [utmContent], [utmId], [isFirstOpen],
/// [deepLinkValue], [params], [matchConfidence]) are optional or defaulted, so
/// existing constructor calls and payloads from older native SDKs keep working.
class PendingDynamicLink {
  const PendingDynamicLink({
    this.appUrl,
    this.destinationUrl,
    this.fallbackUrl,
    this.clickId,
    this.isDeferred = false,
    this.matchType,
    this.outcome,
    this.utmSource,
    this.utmMedium,
    this.utmCampaign,
    this.shortUrl,
    this.utmTerm,
    this.utmContent,
    this.utmId,
    this.isFirstOpen = false,
    this.deepLinkValue,
    this.params = const <String, String>{},
    this.matchConfidence,
  });

  final String? appUrl;
  final String? destinationUrl;
  final String? fallbackUrl;
  final String? clickId;
  final bool isDeferred;
  final String? matchType;
  final String? outcome;
  final String? utmSource;
  final String? utmMedium;
  final String? utmCampaign;
  final String? shortUrl;

  /// [utmTerm] from the JSON resolve, or null when absent.
  final String? utmTerm;

  /// [utmContent] from the JSON resolve, or null when absent.
  final String? utmContent;

  /// [utmId] from the JSON resolve, or null when absent.
  final String? utmId;

  /// True when this link was resolved by the install's first-open deferred
  /// check. False for links from older native SDKs, which do not report it.
  final bool isFirstOpen;

  /// Custom deep link value configured on the Dynamic Link, or null.
  final String? deepLinkValue;

  /// Custom string key-values (deep link data) configured on the Dynamic
  /// Link. Empty when the link carries none or the payload predates 1.1.0.
  final Map<String, String> params;

  /// Match confidence reported by the native SDK, or null when not provided.
  final double? matchConfidence;

  factory PendingDynamicLink.fromMap(Map<dynamic, dynamic> map) {
    bool truthy(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
    // Absent or empty values are null, never an empty string (AC-G2-7).
    String? optionalString(dynamic v) {
      if (v is! String || v.isEmpty) return null;
      return v;
    }

    return PendingDynamicLink(
      appUrl: map['appUrl'] as String?,
      destinationUrl: map['destinationUrl'] as String?,
      fallbackUrl: map['fallbackUrl'] as String?,
      clickId: map['clickId'] as String?,
      isDeferred: truthy(map['isDeferred']),
      matchType: map['matchType'] as String?,
      outcome: map['outcome'] as String?,
      utmSource: map['utmSource'] as String?,
      utmMedium: map['utmMedium'] as String?,
      utmCampaign: map['utmCampaign'] as String?,
      shortUrl: map['shortUrl'] as String?,
      utmTerm: optionalString(map['utmTerm']),
      utmContent: optionalString(map['utmContent']),
      utmId: optionalString(map['utmId']),
      isFirstOpen: truthy(map['isFirstOpen']),
      deepLinkValue: optionalString(map['deepLinkValue']),
      params: _parseParams(map['params']),
      matchConfidence: _parseConfidence(map['matchConfidence']),
    );
  }

  /// Serializes with the same camelCase keys the native bridges use.
  /// Absent optional values are encoded as null; [params] is always a map.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'appUrl': appUrl,
      'destinationUrl': destinationUrl,
      'fallbackUrl': fallbackUrl,
      'clickId': clickId,
      'isDeferred': isDeferred,
      'matchType': matchType,
      'outcome': outcome,
      'utmSource': utmSource,
      'utmMedium': utmMedium,
      'utmCampaign': utmCampaign,
      'shortUrl': shortUrl,
      'utmTerm': utmTerm,
      'utmContent': utmContent,
      'utmId': utmId,
      'isFirstOpen': isFirstOpen,
      'deepLinkValue': deepLinkValue,
      'params': Map<String, String>.of(params),
      'matchConfidence': matchConfidence,
    };
  }

  static Map<String, String> _parseParams(dynamic raw) {
    if (raw is! Map || raw.isEmpty) return const <String, String>{};
    final out = <String, String>{};
    raw.forEach((dynamic key, dynamic value) {
      if (key is String && value is String) {
        out[key] = value;
      }
    });
    return Map<String, String>.unmodifiable(out);
  }

  static double? _parseConfidence(dynamic raw) {
    double? value;
    if (raw is num) {
      value = raw.toDouble();
    } else if (raw is String) {
      value = double.tryParse(raw);
    }
    if (value == null || value.isNaN || value.isInfinite) return null;
    return value;
  }
}

/// Flutter wrapper around [dashlink-android](https://github.com/Dashlink-ai/dashlink-android)
/// and [dashlink-ios](https://github.com/Dashlink-ai/dashlink-ios).
class Dashlink {
  Dashlink._();

  static const MethodChannel _channel = MethodChannel('ai.dashlink/sdk');

  static const String sdkVersion = '1.1.0';

  /// Persist a Dynamic Link API key (dlk_sdk_…) before any resolve.
  static Future<void> configure(String apiKey) async {
    await _channel.invokeMethod<void>('configure', {'apiKey': apiKey});
  }

  /// Hosts the SDK may treat as Dynamic Link domains. Required. An empty list
  /// lets any https URL with a back-half through.
  static Future<void> setDynamicLinkHosts(List<String> hosts) async {
    await _channel.invokeMethod<void>('setDynamicLinkHosts', {'hosts': hosts});
  }

  /// Live tap (App Link / Universal Link) plus first-open deferred recovery.
  ///
  /// Native Android runs Play Install Referrer on first open. Native iOS
  /// reads the pasteboard. Both JSON-resolve and join via click_id.
  static Future<PendingDynamicLink?> getDynamicLink() async {
    final raw = await _channel.invokeMapMethod<String, dynamic>('getDynamicLink');
    if (raw == null) return null;
    return PendingDynamicLink.fromMap(raw);
  }

  /// iOS: Universal Link handler. Android: equivalent to [getDynamicLink]
  /// when the activity intent already carries the https URL.
  static Future<PendingDynamicLink?> handleUniversalLink(String url) async {
    final raw = await _channel.invokeMapMethod<String, dynamic>(
      'handleUniversalLink',
      {'url': url},
    );
    if (raw == null) return null;
    return PendingDynamicLink.fromMap(raw);
  }

  /// The first non-null link resolved on this install, stored locally by the
  /// native SDK, or null if none has been resolved (or since
  /// [clearStoredLinks]).
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK is older than 1.1.0.
  static Future<PendingDynamicLink?> getFirstLink() => _storedLink('getFirstLink');

  /// The most recent non-null link resolved on this install, stored locally by
  /// the native SDK, or null if none has been resolved (or since
  /// [clearStoredLinks]).
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK is older than 1.1.0.
  static Future<PendingDynamicLink?> getLatestLink() => _storedLink('getLatestLink');

  /// Clears the locally stored first and latest links. A later non-null
  /// resolve stores both again.
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK is older than 1.1.0.
  static Future<void> clearStoredLinks() async {
    await _channel.invokeMethod<void>('clearStoredLinks');
  }

  /// Enables or disables the probabilistic matching signals the native Android
  /// SDK adds to the first-open resolve. Call before the first
  /// [getDynamicLink]. On iOS this is a no-op when the native iOS SDK has no
  /// probabilistic matching.
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK is older than 1.1.0.
  static Future<void> setProbabilisticMatchingEnabled(bool enabled) async {
    await _channel.invokeMethod<void>(
      'setProbabilisticMatchingEnabled',
      {'enabled': enabled},
    );
  }

  /// Whether probabilistic matching signals are enabled on the native SDK.
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK is older than 1.1.0.
  static Future<bool> isProbabilisticMatchingEnabled() async {
    final enabled = await _channel.invokeMethod<bool>('isProbabilisticMatchingEnabled');
    return enabled ?? false;
  }

  static Future<PendingDynamicLink?> _storedLink(String method) async {
    final raw = await _channel.invokeMapMethod<String, dynamic>(method);
    if (raw == null) return null;
    return PendingDynamicLink.fromMap(raw);
  }
}
