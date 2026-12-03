# Changelog

## 1.0.2

- Align native pins with Android/iOS SDK **1.0.2** (Maven, CocoaPods/SPM).
- Repository and docs URLs point to **Dashlink-ai** org.
- CI (`dart analyze`, `pub publish --dry-run`, iOS pod lint) and pub.dev publish workflow.
- First pub.dev release as package **`dashlink`**.

## Unreleased

- **Breaking:** `Dashlink.configure(apiKey)` is required before `getDynamicLink` / `handleUniversalLink`. Use a Dynamic Link key (`dlk_sdk_…`).

## 1.0.0

- Method channel wrapper around Dashlink Android and iOS SDKs.
- `Dashlink.getDynamicLink` / `handleUniversalLink` returning `PendingDynamicLink`.
- Example app.