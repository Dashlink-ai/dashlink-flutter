# dashlink (Flutter)

Flutter wrapper around the native Dashlink SDKs:

- Android: [dashlink-android](https://github.com/dashlink/dashlink-android) (`getDynamicLink` + Play Install Referrer)
- iOS: [dashlink-ios](https://github.com/dashlink/dashlink-ios) (`handleUniversalLink` + pasteboard first-open)

Routing still requires an `autoVerify` intent-filter / `applinks:` host in the **native** app. This plugin does not replace association.

```dart
final pending = await Dashlink.getDynamicLink();
pending?.appUrl; // plus isDeferred, clickId, utm*
```

## Install

```yaml
dependencies:
  dashlink: ^1.0.0
```

Also add the native SDKs (the plugin `compileOnly` / CocoaPods-depends them):

**Android** `app/build.gradle.kts`:

```kotlin
implementation("ai.dashlink:dashlink-android:1.0.0")
```

**iOS** `ios/Podfile` (or let the plugin’s podspec pull `Dashlink ~> 1.0.0`).

Declare the Dynamic Link host in `AndroidManifest.xml` and Associated Domains. See the native READMEs.

## Deferred

First open after a store install is handled by the native SDKs. Call `Dashlink.getDynamicLink()` at startup. iOS may show a paste banner; see [dashlink-ios deferred docs](https://github.com/dashlink/dashlink-ios/blob/main/docs/deferred-deep-linking.md).

## Tracking

Same `click_id` join as native. This wrapper does not add MMP / SKAN behaviour.

Native docs: [Android](https://github.com/dashlink/dashlink-android) · [iOS](https://github.com/dashlink/dashlink-ios)
