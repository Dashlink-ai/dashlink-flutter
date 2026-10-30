# dashlink (Flutter)

Flutter plugin around the native Dashlink SDKs:

- Android: [dashlink-android](https://github.com/dashlink/dashlink-android) (`getDynamicLink` + Play Install Referrer)
- iOS: [dashlink-ios](https://github.com/dashlink/dashlink-ios) (`handleUniversalLink` + pasteboard first-open)

Routing still requires an `autoVerify` intent-filter / `applinks:` host in the **native** app. This plugin does not replace association. It is not an MMP: no SKAdNetwork, no in-app events, no link creation.

```dart
await Dashlink.configure('dlk_sdk_…');
await Dashlink.setDynamicLinkHosts(['yourbrand.dshl.in']);

final pending = await Dashlink.getDynamicLink();
pending?.appUrl;

final live = await Dashlink.handleUniversalLink(url);
live?.appUrl;
```

## Two calls

| Call | What it does |
|---|---|
| `getDynamicLink()` | Startup. Android reads the current activity intent and, on first open, Play Install Referrer. iOS runs the pasteboard deferred check only. |
| `handleUniversalLink(url)` | Live tap. Forward every URL from the app-links stream. Required on iOS. |

`setDynamicLinkHosts` is required the same way as the native SDKs. Call it after `configure`. An empty list lets any https URL with a back-half through. On Android the plugin stores the list and reapplies it after `configure`, because native `configure` replaces the singleton.

## Install

```yaml
dependencies:
  dashlink: ^1.0.0
```

Also add the native SDKs:

**Android** `app/build.gradle.kts`:

```kotlin
implementation("ai.dashlink:dashlink-android:1.0.0")
```

**iOS**: the plugin podspec pulls `pod 'Dashlink', '~> 1.0.0'`.

Declare the Dynamic Link host in `AndroidManifest.xml` and Associated Domains.

## API key

Create a Dynamic Link API key (Settings → API Keys → Type Dynamic Link) and call `configure` before resolve. REST keys (`dlk_live_`) are rejected.

## Docs

- [Getting started](docs/getting-started.md)
- [Deferred deep linking](docs/deferred-deep-linking.md)
- [Tracking](docs/tracking.md)
