import 'package:flutter/services.dart';

/// Published plugin version (keep in sync with [pubspec.yaml]).
const String dashlinkSdkVersion = '1.0.2';

/// Resolved Dynamic Link. Mirrors the native `PendingDynamicLink` payload.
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

  factory PendingDynamicLink.fromMap(Map<dynamic, dynamic> map) {
    bool truthy(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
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
    );
  }
}

/// Flutter wrapper around [dashlink-android](https://github.com/dashlink/dashlink-android)
/// and [dashlink-ios](https://github.com/dashlink/dashlink-ios).
class Dashlink {
  Dashlink._();

  static const MethodChannel _channel = MethodChannel('ai.dashlink/sdk');

  static const String sdkVersion = '1.0.0';

  /// Persist a Dynamic Link API key (`dlk_sdk_…`) before any resolve.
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
  /// reads the pasteboard. Both JSON-resolve and join via `click_id`.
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
}
