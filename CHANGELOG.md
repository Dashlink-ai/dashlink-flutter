# Changelog

## Unreleased

- **Breaking:** `Dashlink.configure(apiKey)` is required before `getDynamicLink` / `handleUniversalLink`. Use a Dynamic Link key (`dlk_sdk_…`).

## 1.0.0

- Method channel wrapper around Dashlink Android and iOS SDKs.
- `Dashlink.getDynamicLink` / `handleUniversalLink` returning `PendingDynamicLink`.
- Example app.
