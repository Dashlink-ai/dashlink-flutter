# dashlink (Flutter)

Flutter plugin around the native Dashlink SDKs:

- Android: [dashlink-android](https://github.com/Dashlink-ai/dashlink-android) (`getDynamicLink` + Play Install Referrer)
- iOS: [dashlink-ios](https://github.com/Dashlink-ai/dashlink-ios) (`handleUniversalLink` + pasteboard first-open)

Routing still requires an `autoVerify` intent-filter / `applinks:` host in the **native** app. This plugin does not replace association. It is not an MMP: no SKAdNetwork, no fingerprinting, and no paid-install attribution.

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
  dashlink: ^1.2.0
```

Also add the native SDKs:

**Android** `app/build.gradle.kts`:

```kotlin
implementation("ai.dashlink:dashlink-android:1.2.0")
```

JitPack alternative: `com.github.Dashlink-ai:dashlink-android:1.2.0` (add `jitpack.io`).

**iOS**: nothing to add. The plugin bundles the Dashlink iOS SDK 1.2.0 sources, because a separate `Dashlink` pod cannot be installed next to the `dashlink` plugin pod (CocoaPods treats the two names as the same framework). Do not add a `Dashlink` pod or the `dashlink-ios` Swift package to a Flutter app.

Declare the Dynamic Link host in `AndroidManifest.xml` and Associated Domains.

## API key

Create a Dynamic Link API key (Settings → API Keys → Type Dynamic Link) and call `configure` before resolve. REST keys (`dlk_live_`) are rejected.

## Creating links from your app (`createLink`)

SDK `1.2.0` can create App Dynamic Links from inside your app via `POST /api/v1/sdk/create_link`.

**Prerequisites:**
- Enable **Allow SDK link creation** (`sdk_create_enabled`, off by default) on your `dlk_sdk_` key in **Settings → API Keys**.
- Configure an allowed destination host (your organization website or allowed destination domains) and a Dynamic Link Template in **Settings → Dynamic Links**. The template chooses the short domain, store URLs, and platform behavior; requests cannot pick a domain directly.

```dart
try {
  final created = await Dashlink.createLink(
    const CreateLinkOptions(
      destinationUrl: 'https://example.com/product/42', // optional when a template provides a default
      templateId: 'tpl_abc123',                         // optional; uses the org default template
      deepLinkValue: 'product/42',
      params: {'sku': '42', 'ref': 'share'},
      utm: CreateLinkUtm(source: 'app_share', medium: 'flutter', campaign: 'referral'),
      dedupeKey: 'product-42-share',                    // optional 24 h dedupe
    ),
  );
  // created.url, created.backHalf, created.domain, created.reused
} on DashlinkException catch (e) {
  switch (e.code) {
    case DashlinkErrorCodes.quotaExceeded:
      // HTTP 402: plan Dynamic Link quota exhausted (hard stop)
      break;
    case DashlinkErrorCodes.rateLimited:
      // HTTP 429: Free 10/min & 100/day, Paid 30/min & 1,000/day (UTC)
      // Check e.retryAfterSeconds
      break;
    case DashlinkErrorCodes.scopeMissing:
      // HTTP 403: sdk_create_enabled is off on this key
      break;
    case DashlinkErrorCodes.sdkCreateDisabled:
      // HTTP 403: org kill switch is off
      break;
    default:
      // unauthorized, key_owner_invalid, invalid_destination, domain_not_allowed,
      // allow_list_empty, template_not_found, back_half_taken, network,
      // api_error (see e.serverCode, e.g. subscription_required), native_version_too_old
      break;
  }
}
```

Each call attaches an `Idempotency-Key` header reused across up to 2 automatic retries (1 s, then 3 s) on network errors and 5xx responses. Links created via the SDK count toward the same plan Dynamic Link quota (HTTP `402 quota_exceeded` hard stop) and are subject to per-key rate limits (**Free:** 10/min & 100/day; **Paid:** 30/min & 1,000/day, UTC).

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

Deferred deep linking uses Play Install Referrer on Android and clipboard handoff on iOS, with no fingerprinting. This plugin is not an MMP and does not do install attribution.

More: [Flutter SDK guide](https://docs.dashlink.ai/guides/app-dynamic-links/flutter) · [Replacing Firebase Dynamic Links](https://dashlink.ai/alternatives/firebase-dynamic-links)

## Docs

- [Getting started](doc/getting-started.md)
- [Deferred deep linking](doc/deferred-deep-linking.md)
- [Tracking](doc/tracking.md)
- [Diagnostics: logging and validateIntegration](doc/diagnostics.md)
