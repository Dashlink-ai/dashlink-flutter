# Getting started

## 1. Create a Dynamic Link API key and configure

In Dashlink: Settings → API Keys → Type **Dynamic Link**. Copy the `dlk_sdk_…` key (shown once).

```dart
await Dashlink.configure('dlk_sdk_…');
await Dashlink.setDynamicLinkHosts(['yourbrand.dshl.in']);
```

REST keys (`dlk_live_`) are rejected. `setDynamicLinkHosts` restricts which https URLs the native SDK treats as Dashlink short URLs. If you skip it, any https URL with a back-half is resolved. On Android the plugin stores the list and reapplies it after `configure`.

## 2. Add the plugin

```yaml
dependencies:
  dashlink: ^1.0.0
```

Also add the native SDKs:

```kotlin
implementation("ai.dashlink:dashlink-android:1.0.0")
```

iOS: the plugin podspec pulls `pod 'Dashlink', '~> 1.0.0'`.

## 3. Declare the Dynamic Link host

Association stays in the native project. This plugin does not invent OS intercept.

- Android: `autoVerify` intent-filter for `yourbrand.dshl.in`.
- iOS: Associated Domains `applinks:yourbrand.dshl.in`.

Reinstall after changing the filter or entitlement so verification runs again.

## 4. Receive a live tap

Forward every URL from the app-links stream (or `uni_links`) into `handleUniversalLink`.

```dart
final pending = await Dashlink.handleUniversalLink(url);
pending?.appUrl; // route
```

On Android, `getDynamicLink()` also reads the current activity intent, so a cold start from an App Link is covered there. On iOS, `getDynamicLink()` is only the pasteboard check. A live Universal Link must go through `handleUniversalLink`.

## 5. Decide whether you need the SDK

- **Routing only** (app already installed, host declared): the OS delivers the short URL. You can parse it yourself or call JSON resolve.
- **Deferred + joinable tracking**: keep this plugin. Call `getDynamicLink()` once at startup.

Without the SDK, a fresh install opens on the home screen and the store tap cannot be joined to first open. Desktop and web builds have no Play referrer and no Universal Link pasteboard.
