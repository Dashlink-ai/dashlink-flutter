# dashlink (Flutter)

Flutter plugin around the native Dashlink SDKs:

- Android: [dashlink-android](https://github.com/Dashlink-ai/dashlink-android) (`getDynamicLink` + Play Install Referrer)
- iOS: [dashlink-ios](https://github.com/Dashlink-ai/dashlink-ios) (`handleUniversalLink` + pasteboard first-open)

Routing still requires an `autoVerify` intent-filter / `applinks:` host in the **native** app. This plugin does not replace association. It is not an MMP: no SKAdNetwork, no in-app events, no link creation.

```dart
import 'package:dashlink/dashlink.dart';

await Dashlink.configure('dlk_sdk_…');
await Dashlink.setDynamicLinkHosts(['demo.dshl.in']);

// iOS: handle the launch URL (if any) first, then run the deferred check.
final live = await Dashlink.handleUniversalLink(url);
live?.appUrl;

final pending = await Dashlink.getDynamicLink();
pending?.appUrl;
```

**Order matters on iOS:** call `handleUniversalLink` with the launch URL (if there is one) before `getDynamicLink()`. On iOS `getDynamicLink()` runs the deferred check, and if it runs first the SDK can't tell that the launch came from a link and may report it as a `deferred_miss`.

## Two calls

| Call | What it does |
|---|---|
| `getDynamicLink()` | Startup. Android reads the current activity intent and, on first open, Play Install Referrer. iOS runs the pasteboard deferred check only. |
| `handleUniversalLink(url)` | Live tap. Forward every URL from the app-links stream. Required on iOS. |

`setDynamicLinkHosts` is required the same way as the native SDKs. Call it after `configure`. An empty list lets any https URL with a back-half through. On Android the plugin stores the list and reapplies it after `configure`, because native `configure` replaces the singleton.

## Install

```yaml
dependencies:
  dashlink: ^1.1.0
```

Also add the native SDKs:

**Android** `app/build.gradle.kts`:

```kotlin
implementation("ai.dashlink:dashlink-android:1.1.0")
```

JitPack alternative: `com.github.Dashlink-ai:dashlink-android:1.1.0` (add `jitpack.io`).

**iOS**: nothing to add. The plugin bundles the Dashlink iOS SDK Phase 1 (G1/G2) sources, because a separate `Dashlink` pod cannot be installed next to the `dashlink` plugin pod (CocoaPods treats the two names as the same framework). Do not add a `Dashlink` pod or the `dashlink-ios` Swift package to a Flutter app.

Declare the Dynamic Link host in `AndroidManifest.xml` and Associated Domains.

## API key

Create a Dynamic Link API key (Settings → API Keys → Type Dynamic Link) and call `configure` before resolve. REST keys (`dlk_live_`) are rejected.

## Migrating from firebase_dynamic_links

Google says Firebase Dynamic Links will shut down on **11 January 2027**. Until then, existing links keep working. After shutdown, links served by Firebase Dynamic Links stop working. Dashlink does not run on Firebase; Dashlink App Dynamic Links are a separate replacement.

| firebase_dynamic_links | Dashlink Flutter plugin |
|---|---|
| Link opened the app when installed | The OS opens the app through Universal Links / App Links on your Dynamic Link host. Forward the URL to `Dashlink.handleUniversalLink(url)`. |
| Link sent users to the store when not installed | Set the iOS, Android and fallback destinations on the Dynamic Link in Dashlink. |
| Original content recovered after a fresh install | Call `Dashlink.getDynamicLink()` once at startup. Android reads Play Install Referrer; iOS reads the pasteboard and may show the system paste prompt. When nothing is recovered it returns `null` and the native SDK sends one `deferred_miss` report per install. |
| `*.page.link` links | These cannot be moved to another provider. Create new links on your Dashlink domain and replace the old links before 11 January 2027. |

Steps:

1. Set up a Dynamic Link domain in Dashlink. There is no default domain: a Free account can claim one `yourbrand.dshl.in` subdomain; connecting your own domain or subdomain starts on Plus and needs an ownership TXT record plus a routing record.
2. Declare that host in your app (`autoVerify` intent-filter on Android, Associated Domains `applinks:` on iOS). Dashlink serves the association files on your link domain, mirrored from your website; the app still has to declare the host.
3. Create a Dynamic Link API key (Settings → API Keys → Type Dynamic Link) and call `Dashlink.configure(...)`, then `Dashlink.setDynamicLinkHosts([...])`.
4. Recreate each link with its destinations, test on a device with the app installed and without it, then replace the old Firebase links in your content.

Deferred deep linking is deterministic only (Play Install Referrer or the iOS pasteboard). This plugin is not an MMP and does not do install attribution.

More: [Flutter SDK guide](https://docs.dashlink.ai/guides/app-dynamic-links/flutter) · [Replacing Firebase Dynamic Links](https://dashlink.ai/alternatives/firebase-dynamic-links)

## Docs

- [Getting started](doc/getting-started.md)
- [Deferred deep linking](doc/deferred-deep-linking.md)
- [Tracking](doc/tracking.md)
- [Diagnostics: logging and validateIntegration](doc/diagnostics.md)
