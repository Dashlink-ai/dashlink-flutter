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
