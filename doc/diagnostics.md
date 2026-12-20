# Diagnostics: logging and validateIntegration (G3)

Debug aids. Logging is off by default.

```dart
import 'package:dashlink/dashlink.dart';

await Dashlink.enableLogging();        // LogLevel.debug
// Dashlink.setLogLevel(LogLevel.info); // optional: pick a level
Dashlink.setLogHandler((level, line) {
  myLogger.log('${level.name}: $line');
});

final report = await Dashlink.validateIntegration();
debugPrint('passed=${report.passed}');
for (final c in report.checks) {
  debugPrint('${c.id} ${c.status.wireName}: ${c.message} ${c.fix ?? ''}');
}

await Dashlink.enableLogging(false);  // LogLevel.none
```

- Log lines go to Logcat (Android) or the unified log (iOS) with the tag
  `Dashlink`, are printed to the Flutter console, and are delivered to the
  handler set with `logHandler` / `setLogHandler`. The handler runs
  asynchronously and exceptions it throws are caught, so it never crashes or
  stalls resolve.
  The handler runs on the Dart event loop, so it must not block
  synchronously (for example with blocking I/O or a busy loop).
- API keys are masked to `dlk_sdk_<first4>...`; logged URLs drop query strings.
- `validateIntegration()` is debug-only and publishes no analytics. `passed`
  is true when no check is `FAIL`.
- Check ids on Android: `key.present`, `hosts.set`, `manifest.intentFilter`,
  `domain.verified`, `association.file`, `server.key`, `server.features`,
  `network`. On iOS: `key.present`, `hosts.set`,
  `entitlement.associatedDomains`, `association.file`, `server.key`,
  `server.features`, `network`.
- When `key.present` fails, `server.key` is `INFO` (not run), never `FAIL`.
- Android: the diagnostics API is reached through the native
  `dashlink-android` SDK. If the native SDK on the device does not include it,
  `enableLogging`, `setLogLevel` and `validateIntegration` throw a
  `PlatformException` with code `native_version_too_old`. iOS uses the
  Dashlink iOS SDK sources bundled in this plugin.
