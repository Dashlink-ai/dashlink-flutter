# Changelog

## 1.2.0

- Phase 2 (G4): CreateLinkOptions.destinationUrl is optional. When it is omitted or blank and a template applies, the template's destination is used; destination_url is left out of the request on both Android and iOS.
- Phase 2 (G4) in-app link creation: Dashlink.createLink(CreateLinkOptions) returning a CreatedLink (url, backHalf, domain, reused), CreateLinkUtm, and Dashlink.setApiBaseUrl(url) (testing and staging only). Failures throw a typed DashlinkException whose code is unauthorized, scope_missing, sdk_create_disabled, key_owner_invalid, quota_exceeded, rate_limited (with retryAfterSeconds from Retry-After), invalid_destination, domain_not_allowed, allow_list_empty, template_not_found, back_half_taken, network, api_error (for subscription_required and other server codes) or native_version_too_old. On Android createLink needs a native dashlink-android build that includes the G4 createLink API and otherwise throws native_version_too_old; iOS uses the bundled Dashlink iOS SDK sources, updated with G4.

- Phase 2 (G3) diagnostics: Dashlink.enableLogging([enabled]), Dashlink.setLogLevel(level), Dashlink.logHandler / Dashlink.setLogHandler(handler), and Dashlink.validateIntegration() returning a ValidationReport of checks (LogLevel, CheckStatus, ValidationCheck). Logging is off by default; API keys are masked. On Android these calls need a native dashlink-android build that includes the G3 diagnostics API and otherwise throw a PlatformException with code native_version_too_old; iOS uses the bundled Dashlink iOS SDK sources, updated with the G3 diagnostics. See doc/diagnostics.md.

## 1.1.0

- Phase 1 (G1/G2): PendingDynamicLink gains utmTerm, utmContent, utmId, isFirstOpen, deepLinkValue, params and matchConfidence (all optional or defaulted; payloads from older native SDKs still parse).
- New methods: Dashlink.getFirstLink(), Dashlink.getLatestLink(), Dashlink.clearStoredLinks(), Dashlink.setProbabilisticMatchingEnabled(bool) and Dashlink.isProbabilisticMatchingEnabled(). On Android they need native dashlink-android 1.1.0 or newer and throw a PlatformException with code native_version_too_old on older native SDKs; existing methods keep working. On iOS the bundled Dashlink iOS SDK sources are updated to the Phase 1 G1/G2 sources; the probabilistic matching calls are a no-op and false on iOS.

- **Breaking:** `Dashlink.configure(apiKey)` is required before `getDynamicLink` / `handleUniversalLink`. Use a Dynamic Link key (`dlk_sdk_…`).

## 1.0.4

- Pin native Dashlink Android **1.0.3** and bundle Dashlink iOS **1.0.3** sources: first-open `deferred_miss` reporting on both platforms, and the iOS deferred check now keeps the pasteboard link until the resolve succeeds (retryable failures retry on the next launch, up to 3 attempts or 72 hours). No Dart API change; `getDynamicLink()` still returns `null` on a miss.

## 1.0.3

- Replace the short license notice with the full Apache License 2.0 text (`LICENSE`, plus `NOTICE`) so pub.dev recognizes the license.
- Add pub.dev topics: `deep-linking`, `dynamic-links`, `deferred-deep-link`.
- Runnable `example/` with Android and iOS platform folders, placeholder host declarations (`autoVerify` intent-filter, Associated Domains) and native SDK 1.0.2 pins.
- README: add "Migrating from firebase_dynamic_links" section.
- Update the package description. Native SDK pins stay at **1.0.2**.

## 1.0.2

- Align native pins with Android/iOS SDK **1.0.2** (Maven, CocoaPods/SPM).
- Repository and docs URLs point to **Dashlink-ai** org.
- CI (`dart analyze`, `pub publish --dry-run`, iOS pod lint) and pub.dev publish workflow.
- First pub.dev release as package **`dashlink`**.

## 1.0.0

- Method channel wrapper around Dashlink Android and iOS SDKs.
- `Dashlink.getDynamicLink` / `handleUniversalLink` returning `PendingDynamicLink`.
- Example app.