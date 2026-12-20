# Getting started

## 1. Create a Dynamic Link API key and configure

In Dashlink: Settings → API Keys → Type **Dynamic Link**. Copy the `dlk_sdk_…` key (shown once).

```dart
import 'package:dashlink/dashlink.dart';

await Dashlink.configure('dlk_sdk_…');
await Dashlink.setDynamicLinkHosts(['demo.dshl.in']);
```

REST keys (`dlk_live_`) are rejected. `setDynamicLinkHosts` restricts which https URLs the native SDK treats as Dashlink short URLs. If you skip it, any https URL with a back-half is resolved. On Android the plugin stores the list and reapplies it after `configure`.

## 2. Add the plugin

```yaml
dependencies:
  dashlink: ^1.2.0
```

Also add the native SDKs:

```kotlin
implementation("ai.dashlink:dashlink-android:1.2.0")
```

JitPack: `com.github.Dashlink-ai:dashlink-android:1.2.0`.

iOS: nothing to add. The plugin bundles the Dashlink iOS SDK Phase 1 (G1/G2) sources ([dashlink-ios](https://github.com/Dashlink-ai/dashlink-ios)). Do not add a separate `Dashlink` pod.

## 3. Declare the Dynamic Link host

Association stays in the native project. This plugin does not invent OS intercept.

- Android: `autoVerify` intent-filter for `demo.dshl.in`.
- iOS: Associated Domains `applinks:demo.dshl.in`.

Reinstall after changing the filter or entitlement so verification runs again.

## 4. Receive a live tap

Forward every URL from the app-links stream (or `uni_links`) into `handleUniversalLink`.

```dart
final pending = await Dashlink.handleUniversalLink(url);
pending?.appUrl;
```

## 5. Deferred first open

Call `getDynamicLink()` once at startup, after `configure` and `setDynamicLinkHosts`.

```dart
final pending = await Dashlink.getDynamicLink();
pending?.appUrl;
```

**Order matters on iOS:** call `handleUniversalLink` with the launch URL (if there is one) before `getDynamicLink()`. On iOS `getDynamicLink()` runs the deferred check, and if it runs first the SDK can't tell that the launch came from a link and may report it as a `deferred_miss`.

See [deferred-deep-linking.md](deferred-deep-linking.md).