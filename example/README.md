# dashlink_example

Runnable sample for the `dashlink` Flutter plugin (Android and iOS).

## Before you run

1. Create a Dynamic Link API key (Settings → API Keys → Type Dynamic Link) and replace `dlk_sdk_REPLACE_ME` in `lib/main.dart`.
2. Replace the placeholder host `demo.dshl.in` with your own Dynamic Link host in:
   - `lib/main.dart` (`setDynamicLinkHosts`)
   - `android/app/src/main/AndroidManifest.xml` (`autoVerify` intent-filter)
   - `ios/Runner/Runner.entitlements` (Associated Domains `applinks:`)
3. Set your own application ID, bundle ID and signing team.

## Native SDK pins

- Android: `implementation("ai.dashlink:dashlink-android:1.0.2")` in `android/app/build.gradle.kts` (the plugin declares it `compileOnly`).
- iOS: the plugin podspec declares `Dashlink ~> 1.0.2`, which is not on CocoaPods Trunk. Add `pod 'Dashlink', :git => 'https://github.com/Dashlink-ai/dashlink-ios.git', :tag => '1.0.2'` to `ios/Podfile` inside `target 'Runner' do`, then run `pod install`.

## Run

```bash
flutter pub get
flutter run
```
