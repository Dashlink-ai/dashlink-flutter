import 'dart:async';

import 'package:flutter/foundation.dart';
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

  static const String sdkVersion = '1.2.0';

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
    final raw =
        await _channel.invokeMapMethod<String, dynamic>('getDynamicLink');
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
  static Future<PendingDynamicLink?> getFirstLink() =>
      _storedLink('getFirstLink');

  /// The most recent non-null link resolved on this install, stored locally by
  /// the native SDK, or null if none has been resolved (or since
  /// [clearStoredLinks]).
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK is older than 1.1.0.
  static Future<PendingDynamicLink?> getLatestLink() =>
      _storedLink('getLatestLink');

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
    final enabled =
        await _channel.invokeMethod<bool>('isProbabilisticMatchingEnabled');
    return enabled ?? false;
  }

  // ---------------------------------------------------------------------
  // Diagnostics (G3): enableLogging, logHandler / setLogHandler,
  // validateIntegration. Debug aids; see doc/diagnostics.md.
  // ---------------------------------------------------------------------

  static DashlinkLogHandler? _logHandler;
  static bool _logCallHandlerInstalled = false;
  static final StreamController<_LogLine> _logLines =
      StreamController<_LogLine>.broadcast(sync: false);
  static bool _printLogsToConsole = true;

  /// Turns SDK diagnostic logging on ([LogLevel.debug]) or off
  /// ([LogLevel.none]). Logging is off by default.
  ///
  /// While enabled, native log lines go to Logcat (Android) or the unified
  /// log (iOS) under the tag `Dashlink`, are printed to the Flutter console,
  /// and are delivered to [logHandler] when one is set. API keys are always
  /// masked (`dlk_sdk_<first4>...`) and logged URLs never include query
  /// parameters.
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK on the device does not provide the diagnostics API yet.
  static Future<void> enableLogging([bool enabled = true]) =>
      setLogLevel(enabled ? LogLevel.debug : LogLevel.none);

  /// Sets the SDK diagnostic log level. [LogLevel.none] turns logging off.
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK on the device does not provide the diagnostics API yet.
  static Future<void> setLogLevel(LogLevel level) async {
    _installLogCallHandler();
    await _channel.invokeMethod<void>('enableLogging', {'level': level.name});
  }

  /// Optional callback that receives Dashlink log lines while logging is
  /// enabled. Set to null to clear it.
  ///
  /// The callback runs asynchronously, after the native call that produced
  /// the line has returned, and any exception it throws is caught, so a
  /// throwing or slow handler never crashes or stalls resolve.
  ///
  /// The handler runs on the Dart event loop, so it must not block
  /// synchronously (for example with blocking I/O or a busy loop); a
  /// blocking handler stalls Dart until it returns.
  static DashlinkLogHandler? get logHandler => _logHandler;
  static set logHandler(DashlinkLogHandler? handler) {
    _logHandler = handler;
    _installLogCallHandler();
  }

  /// Registers (or clears, with null) the Dashlink log handler. Same as
  /// assigning [logHandler].
  static void setLogHandler(DashlinkLogHandler? handler) {
    logHandler = handler;
  }

  /// Checks this app's Dashlink integration and returns a [ValidationReport].
  ///
  /// Debug-only aid: it never publishes `app_open` or `deferred_open`
  /// analytics. Checks run in parallel in the native SDK with a 5 s per-check
  /// timeout and a total of at most 10 s. [ValidationReport.passed] is true
  /// when no check is [CheckStatus.fail].
  ///
  /// Throws a [PlatformException] with code "native_version_too_old" when the
  /// native SDK on the device does not provide the diagnostics API yet.
  static Future<ValidationReport> validateIntegration() async {
    final raw =
        await _channel.invokeMapMethod<String, dynamic>('validateIntegration');
    return ValidationReport.fromMap(raw ?? const <String, dynamic>{});
  }

  static void _installLogCallHandler() {
    if (_logCallHandlerInstalled) return;
    _logCallHandlerInstalled = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onLog') return null;
      final args = call.arguments;
      if (args is Map) {
        final level = LogLevel.fromName(args['level']);
        final message = args['message']?.toString() ?? '';
        Timer.run(() => _logLines.add(_LogLine(level, message)));
      }
      return null;
    });
    _logLines.stream.listen(_deliverLogLine);
  }

  static void _deliverLogLine(_LogLine line) {
    if (_printLogsToConsole) {
      debugPrint('Dashlink [${line.level.name}] ${line.message}');
    }
    final handler = _logHandler;
    if (handler == null) return;
    try {
      handler(line.level, line.message);
    } catch (error) {
      // A throwing app handler must never crash the SDK (AC-G3-7).
      assert(() {
        debugPrint('Dashlink logHandler threw: $error');
        return true;
      }());
    }
  }

  /// Test seam: when false, log lines are not printed with [debugPrint].
  @visibleForTesting
  static set debugPrintLogsToConsole(bool value) => _printLogsToConsole = value;

// -------------------------------------------------------------------------
// In-app link creation (G4): createLink, setApiBaseUrl.
// -------------------------------------------------------------------------

  /// Creates a Dynamic Link from the app with a create-enabled SDK key
  /// (`sdk_create_enabled`). Returns the created (or reused) [CreatedLink].
  ///
  /// The native SDK sends `POST {apiBaseUrl}/api/v1/sdk/create_link` with the
  /// configured `dlk_sdk_` key, generates one `Idempotency-Key` (UUID) per
  /// call and reuses it on its at most two retries (1 s, then 3 s backoff) of
  /// transport errors and 5xx responses. 4xx responses are never retried.
  ///
  /// Throws a [DashlinkException] on failure. Its [DashlinkException.code] is
  /// one of `unauthorized`, `scope_missing`, `sdk_create_disabled`,
  /// `key_owner_invalid`, `quota_exceeded`, `rate_limited` (see
  /// [DashlinkException.retryAfterSeconds]), `invalid_destination`,
  /// `domain_not_allowed`, `allow_list_empty`, `template_not_found`,
  /// `back_half_taken`, `network`, `api_error` (for
  /// `subscription_required` and other server codes, see
  /// [DashlinkException.serverCode]) or `native_version_too_old` when the
  /// native SDK on the device does not provide `createLink` yet.
  ///
  /// On iOS the bundled Dashlink iOS SDK sources provide `createLink`. On
  /// Android it needs a native dashlink-android build that includes the G4
  /// `createLink` API.
  static Future<CreatedLink> createLink(CreateLinkOptions options) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'createLink',
        options.toMap(),
      );
      if (raw == null) {
        throw const DashlinkException(
          code: DashlinkErrorCodes.apiError,
          message: 'createLink returned no result',
        );
      }
      return CreatedLink.fromMap(raw);
    } on PlatformException catch (e) {
      throw DashlinkException.fromPlatformException(e);
    } on MissingPluginException catch (e) {
      throw DashlinkException(
        code: DashlinkErrorCodes.nativeVersionTooOld,
        message:
            e.message ?? 'createLink is not implemented by this plugin build',
      );
    }
  }

  /// Overrides the API base URL used by [createLink] (default
  /// `https://api.dashlink.ai`). Testing and staging only, for example
  /// `https://stagingapi.dashlink.ai`.
  ///
  /// Throws a [DashlinkException] with code `invalid_argument` when [url] is
  /// not an absolute http(s) URL, or `native_version_too_old` when the native
  /// SDK does not provide the G4 API yet.
  static Future<void> setApiBaseUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      throw DashlinkException(
        code: DashlinkErrorCodes.invalidArgument,
        message: 'setApiBaseUrl needs an absolute http(s) URL, got "$url"',
      );
    }
    try {
      await _channel
          .invokeMethod<void>('setApiBaseUrl', {'url': uri.toString()});
    } on PlatformException catch (e) {
      throw DashlinkException.fromPlatformException(e);
    } on MissingPluginException catch (e) {
      throw DashlinkException(
        code: DashlinkErrorCodes.nativeVersionTooOld,
        message: e.message ??
            'setApiBaseUrl is not implemented by this plugin build',
      );
    }
  }

  static Future<PendingDynamicLink?> _storedLink(String method) async {
    final raw = await _channel.invokeMapMethod<String, dynamic>(method);
    if (raw == null) return null;
    return PendingDynamicLink.fromMap(raw);
  }
}

/// Verbosity level for Dashlink SDK diagnostic logging.
///
/// Logging is [LogLevel.none] (off) by default. [Dashlink.enableLogging] turns
/// it on at [LogLevel.debug] unless it is disabled again.
enum LogLevel {
  none,
  error,
  info,
  debug;

  /// Parses a native level name ("none", "error", "info", "debug").
  static LogLevel fromName(Object? raw) {
    final name = raw?.toString().toLowerCase();
    for (final level in LogLevel.values) {
      if (level.name == name) return level;
    }
    return LogLevel.none;
  }
}

/// Receives Dashlink SDK log lines while logging is enabled.
///
/// Delivered asynchronously on the Dart event loop, never inline on a resolve.
/// Exceptions thrown by the handler are caught and never reach the SDK.
typedef DashlinkLogHandler = void Function(LogLevel level, String message);

/// Outcome status of one check in a [ValidationReport].
enum CheckStatus {
  pass,
  warn,
  fail,
  info;

  /// Parses the native status name ("PASS", "WARN", "FAIL", "INFO").
  /// Unknown values map to [CheckStatus.info].
  static CheckStatus fromName(Object? raw) {
    switch (raw?.toString().toUpperCase()) {
      case 'PASS':
        return CheckStatus.pass;
      case 'WARN':
        return CheckStatus.warn;
      case 'FAIL':
        return CheckStatus.fail;
      default:
        return CheckStatus.info;
    }
  }

  /// The cross-platform status name ("PASS", "WARN", "FAIL", "INFO").
  String get wireName => name.toUpperCase();
}

/// One diagnostic check returned by [Dashlink.validateIntegration].
class ValidationCheck {
  const ValidationCheck({
    required this.id,
    required this.status,
    required this.message,
    this.fix,
  });

  /// Stable cross-platform check id, for example `key.present`.
  ///
  /// Android reports `key.present`, `hosts.set`, `manifest.intentFilter`,
  /// `domain.verified`, `association.file`, `server.key`, `server.features`
  /// and `network`. iOS reports `key.present`, `hosts.set`,
  /// `entitlement.associatedDomains`, `association.file`, `server.key`,
  /// `server.features` and `network`.
  final String id;
  final CheckStatus status;
  final String message;

  /// One-line remedy, or null when the check passed or none applies.
  final String? fix;

  factory ValidationCheck.fromMap(Map<dynamic, dynamic> map) {
    final fix = map['fix'];
    return ValidationCheck(
      id: map['id']?.toString() ?? '',
      status: CheckStatus.fromName(map['status']),
      message: map['message']?.toString() ?? '',
      fix: (fix is String && fix.isNotEmpty) ? fix : null,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'status': status.wireName,
        'message': message,
        'fix': fix,
      };

  @override
  String toString() => 'ValidationCheck($id, ${status.wireName}: $message)';
}

/// Result of [Dashlink.validateIntegration].
class ValidationReport {
  const ValidationReport({required this.passed, required this.checks});

  /// True if and only if no check has status [CheckStatus.fail].
  final bool passed;
  final List<ValidationCheck> checks;

  /// Alias of [passed].
  bool get ok => passed;

  factory ValidationReport.fromMap(Map<dynamic, dynamic> map) {
    final checks = <ValidationCheck>[];
    final raw = map['checks'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) checks.add(ValidationCheck.fromMap(item));
      }
    }
    // passed = no check is FAIL (spec v3.1 section 5).
    final noFail = checks.every((c) => c.status != CheckStatus.fail);
    return ValidationReport(
      passed: noFail,
      checks: List<ValidationCheck>.unmodifiable(checks),
    );
  }

  /// The check with [id], or null when this platform does not report it.
  ValidationCheck? check(String id) {
    for (final c in checks) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'passed': passed,
        'checks': checks.map((c) => c.toMap()).toList(),
      };
}

class _LogLine {
  const _LogLine(this.level, this.message);
  final LogLevel level;
  final String message;
}

/// Error codes carried by [DashlinkException.code] for [Dashlink.createLink]
/// and [Dashlink.setApiBaseUrl] (spec v3.1 section 6).
abstract final class DashlinkErrorCodes {
  /// 401: the SDK key is missing, invalid, expired or revoked, or the SDK is
  /// not configured with a `dlk_sdk_` key.
  static const String unauthorized = 'unauthorized';

  /// 403 `scope_missing`: the SDK key is not enabled for link creation.
  static const String scopeMissing = 'scope_missing';

  /// 403 `sdk_create_disabled`: the organization kill switch is on.
  static const String sdkCreateDisabled = 'sdk_create_disabled';

  /// 403 `key_owner_invalid`: the key creator is no longer an active member
  /// of the organization.
  static const String keyOwnerInvalid = 'key_owner_invalid';

  /// 402 `quota_exceeded`: the plan's dynamic link quota is exhausted.
  static const String quotaExceeded = 'quota_exceeded';

  /// 429 `rate_limited` or `daily_cap_exceeded`.
  static const String rateLimited = 'rate_limited';

  /// 422 `invalid_destination`.
  static const String invalidDestination = 'invalid_destination';

  /// 422 `domain_not_allowed`: the destination host is not allow-listed.
  static const String domainNotAllowed = 'domain_not_allowed';

  /// 422 `allow_list_empty`: the organization has no allowed hosts.
  static const String allowListEmpty = 'allow_list_empty';

  /// 422 `template_not_found`.
  static const String templateNotFound = 'template_not_found';

  /// 422 `back_half_taken`.
  static const String backHalfTaken = 'back_half_taken';

  /// Offline, timeout or connection failure after the native retries.
  static const String network = 'network';

  /// Any other server error, for example 403 `subscription_required` or
  /// other 422 validation codes. See [DashlinkException.serverCode].
  static const String apiError = 'api_error';

  /// The native SDK on the device does not provide this method yet (AC-X-1).
  static const String nativeVersionTooOld = 'native_version_too_old';

  /// A local argument was rejected before any request, for example a
  /// [Dashlink.setApiBaseUrl] value that is not an absolute http(s) URL.
  static const String invalidArgument = 'invalid_argument';

  /// Every code listed above.
  static const Set<String> all = <String>{
    unauthorized,
    scopeMissing,
    sdkCreateDisabled,
    keyOwnerInvalid,
    quotaExceeded,
    rateLimited,
    invalidDestination,
    domainNotAllowed,
    allowListEmpty,
    templateNotFound,
    backHalfTaken,
    network,
    apiError,
    nativeVersionTooOld,
    invalidArgument,
  };
}

/// Typed error thrown by [Dashlink.createLink] and [Dashlink.setApiBaseUrl].
class DashlinkException implements Exception {
  const DashlinkException({
    required this.code,
    this.message,
    this.retryAfterSeconds,
    this.statusCode,
    this.serverCode,
  });

  /// One of the [DashlinkErrorCodes] values.
  final String code;

  /// Human-readable description, when the native side provided one.
  final String? message;

  /// Seconds from the `Retry-After` response header, for
  /// [DashlinkErrorCodes.rateLimited]. Null when the header was absent or not
  /// an integer.
  final int? retryAfterSeconds;

  /// HTTP status returned by the server, when known.
  final int? statusCode;

  /// Server error code from the `{"error":{"code","message"}}` envelope,
  /// for example `subscription_required` or `daily_cap_exceeded`.
  final String? serverCode;

  /// True for [DashlinkErrorCodes.rateLimited].
  bool get isRateLimited => code == DashlinkErrorCodes.rateLimited;

  /// Maps a native [PlatformException] to a [DashlinkException].
  ///
  /// Native details may be a map with `retryAfterSeconds`, `statusCode`
  /// and `serverCode`. Unknown native codes become
  /// [DashlinkErrorCodes.apiError] and are kept in [serverCode].
  factory DashlinkException.fromPlatformException(PlatformException e) {
    final details = e.details;
    int? retryAfter;
    int? status;
    String? serverCode;
    if (details is Map) {
      retryAfter = _asInt(details['retryAfterSeconds']);
      status = _asInt(details['statusCode']);
      final sc = details['serverCode'];
      if (sc is String && sc.isNotEmpty) serverCode = sc;
    } else {
      retryAfter = _asInt(details);
    }
    final known = DashlinkErrorCodes.all.contains(e.code);
    return DashlinkException(
      code: known ? e.code : DashlinkErrorCodes.apiError,
      message: e.message,
      retryAfterSeconds: retryAfter,
      statusCode: status,
      serverCode: serverCode ?? (known ? null : e.code),
    );
  }

  static int? _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  @override
  String toString() {
    final parts = <String>[
      'code: $code',
      if (serverCode != null) 'serverCode: $serverCode',
      if (statusCode != null) 'statusCode: $statusCode',
      if (retryAfterSeconds != null) 'retryAfterSeconds: $retryAfterSeconds',
      if (message != null) 'message: $message',
    ];
    return 'DashlinkException(${parts.join(', ')})';
  }
}

/// UTM parameters for [CreateLinkOptions.utm]. Serialized as the `utm`
/// object (`source`, `medium`, `campaign`, `term`, `content`).
class CreateLinkUtm {
  const CreateLinkUtm({
    this.source,
    this.medium,
    this.campaign,
    this.term,
    this.content,
  });

  final String? source;
  final String? medium;
  final String? campaign;
  final String? term;
  final String? content;

  /// Map sent over the method channel. Null and empty values are omitted.
  Map<String, String> toMap() {
    final out = <String, String>{};
    void put(String key, String? value) {
      if (value != null && value.isNotEmpty) out[key] = value;
    }

    put('source', source);
    put('medium', medium);
    put('campaign', campaign);
    put('term', term);
    put('content', content);
    return out;
  }

  /// True when no UTM value is set.
  bool get isEmpty => toMap().isEmpty;
}

/// Options for [Dashlink.createLink] (spec v3.1 section 6,
/// `POST /api/v1/sdk/create_link`).
///
/// [destinationUrl] is the optional https web fallback destination. When it is
/// null or blank and a template applies ([templateId], or the organization's
/// default template), the template's destination is used (spec v3.1 section 6
/// req 3(a)). The template is
/// [templateId], or the organization's default template when [templateId] is
/// null. The template decides the domain, store URLs and
/// platform behaviour; the request cannot choose a domain.
class CreateLinkOptions {
  const CreateLinkOptions({
    this.destinationUrl,
    this.templateId,
    this.deepLinkValue,
    this.params = const <String, String>{},
    this.utm,
    this.backHalf,
    this.title,
    this.dedupeKey,
    this.expiresInSeconds,
  });

  /// Optional https web fallback destination. Null or blank means the
  /// template's destination is used.
  final String? destinationUrl;
  final String? templateId;
  final String? deepLinkValue;

  /// Custom string key-values (deep link data, G1 limits).
  final Map<String, String> params;
  final CreateLinkUtm? utm;

  /// Optional custom back-half.
  final String? backHalf;
  final String? title;

  /// Optional dedupe key; a match within 24 h returns the existing link with
  /// [CreatedLink.reused] true.
  final String? dedupeKey;
  final int? expiresInSeconds;

  /// Arguments for the `createLink` method channel call (camelCase keys,
  /// the same keys the native bridges read). Null and empty optionals are
  /// omitted so template defaults apply.
  Map<String, dynamic> toMap() {
    final out = <String, dynamic>{};
    void put(String key, String? value) {
      if (value != null && value.isNotEmpty) out[key] = value;
    }

    put('destinationUrl', destinationUrl);
    put('templateId', templateId);
    put('deepLinkValue', deepLinkValue);
    if (params.isNotEmpty) out['params'] = Map<String, String>.of(params);
    final utmMap = utm?.toMap();
    if (utmMap != null && utmMap.isNotEmpty) out['utm'] = utmMap;
    put('backHalf', backHalf);
    put('title', title);
    put('dedupeKey', dedupeKey);
    if (expiresInSeconds != null) out['expiresInSeconds'] = expiresInSeconds;
    return out;
  }

  /// JSON body for `POST /api/v1/sdk/create_link` (snake_case wire names).
  /// Null and empty optionals are omitted.
  Map<String, dynamic> toJson() {
    final m = toMap();
    final out = <String, dynamic>{};
    const names = <String, String>{
      'destinationUrl': 'destination_url',
      'templateId': 'template_id',
      'deepLinkValue': 'deep_link_value',
      'params': 'params',
      'utm': 'utm',
      'backHalf': 'back_half',
      'title': 'title',
      'dedupeKey': 'dedupe_key',
      'expiresInSeconds': 'expires_in_seconds',
    };
    names.forEach((camel, snake) {
      if (m.containsKey(camel)) out[snake] = m[camel];
    });
    return out;
  }
}

/// Result of a successful [Dashlink.createLink] call.
class CreatedLink {
  const CreatedLink({
    required this.url,
    required this.backHalf,
    required this.domain,
    required this.reused,
  });

  /// The short Dynamic Link URL, for example `https://yourbrand.dshl.in/Ab12Cd`.
  final String url;
  final String backHalf;
  final String domain;

  /// True when the server returned an existing link (24 h dedupe or an
  /// `Idempotency-Key` replay).
  final bool reused;

  factory CreatedLink.fromMap(Map<dynamic, dynamic> map) {
    bool truthy(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
    return CreatedLink(
      url: map['url']?.toString() ?? '',
      backHalf: map['backHalf']?.toString() ?? '',
      domain: map['domain']?.toString() ?? '',
      reused: truthy(map['reused']),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'url': url,
        'backHalf': backHalf,
        'domain': domain,
        'reused': reused,
      };

  @override
  String toString() =>
      'CreatedLink(url: $url, backHalf: $backHalf, domain: $domain, reused: $reused)';
}
