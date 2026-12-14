# Getting started

## 1. Create a Dynamic Link API key and configure

In Dashlink: Settings → API Keys → Type **Dynamic Link**. Copy the `dlk_sdk_…` key (shown once).

```dart
await Dashlink.configure('dlk_sdk_…');
await Dashlink.setDynamicLinkHosts(['demo.dshl.in']);
```

REST keys (`dlk_live_`) are rejected. `setDynamicLinkHosts` restricts which https URLs the native SDK treats as Dashlink short URLs. If you skip it, any https URL with a back-half is resolved. On Android the plugin stores the list and reapplies it after `configure`.

## 2. Add the plugin

```yaml
dependencies:
  dashlink: ^1.0.2
```

Also add the native SDKs:

```kotlin
implementation("ai.dashlink:dashlink-android:1.0.2")
```

JitPack: `com.github.Dashlink-ai:dashlink-android:1.0.2`.

iOS: CocoaPods Trunk no longer accepts new pods. Add `pod 'Dashlink', :git => 'https://github.com/Dashlink-ai/dashlink-ios.git', :tag => '1.0.2'` to your app's `ios/Podfile` (inside `target 'Runner' do`) and run `pod install`. Source: [dashlink-ios](https://github.com/Dashlink-ai/dashlink-ios).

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

See [deferred-deep-linking.md](deferred-deep-linking.md).