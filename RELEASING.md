# Releasing `dashlink` (Flutter)

Checklist for maintainers. Use the **engineering-dashlink** Git identity on release commits.

### GitHub account (public attribution)

Tags, pushes, and **Actions → Run workflow** are attributed to the **GitHub user** that performed the push or dispatch—not the commit author name. On public org repos, use only **`engineering-dashlink`**:

```bash
gh auth switch -h github.com -u engineering-dashlink
gh auth setup-git -h github.com
```

Then push tags and any manual workflow dispatch from that session. Personal accounts should not push to `Dashlink-ai/*` or trigger org workflows.

## Before every release

1. Bump `version` in [`pubspec.yaml`](pubspec.yaml), [`android/build.gradle`](android/build.gradle), [`ios/dashlink.podspec`](ios/dashlink.podspec), and [`Dashlink.sdkVersion`](lib/dashlink.dart).
2. Update native install pins in README and [`doc/getting-started.md`](doc/getting-started.md). For iOS, re-copy `Sources/Dashlink/*.swift` from the matching [dashlink-ios](https://github.com/Dashlink-ai/dashlink-ios) tag into [`ios/Classes/DashlinkSDK/`](ios/Classes/DashlinkSDK/) (the plugin cannot depend on the `Dashlink` pod: its name collides with the `dashlink` plugin pod).
3. Add a section to [`CHANGELOG.md`](CHANGELOG.md).
4. Ensure **CI** passes on `main` (`dart analyze`, `dart pub publish --dry-run`, iOS pod lint).

## pub.dev one-time setup

See [`doc/pub-publish-setup.md`](doc/pub-publish-setup.md). The **first** pub.dev version must be uploaded by a signed-in user; CI OIDC works for subsequent releases after the package exists.

## Git tag (pub.dev + GitHub)

```bash
git checkout main
git pull
git tag -a 1.0.x -m "Release 1.0.x"
git push origin 1.0.x
```

Tag push runs **pub publish** when `PUB_TOKEN` is configured.

## Repository visibility

Ship from a **public** repo when the version is consumer-ready (first **1.0.2** release):

```bash
gh repo edit Dashlink-ai/dashlink-flutter --visibility public
```

Run that as **engineering-dashlink**.

## After publish

- Confirm `curl -sS https://pub.dev/api/packages/dashlink | jq '.latest.version'`.
- Mintlify [Flutter guide](https://docs.dashlink.ai/guides/app-dynamic-links/flutter) install pin matches README.
- Scan GitHub Actions; delete any workflow runs whose actor is not **engineering-dashlink**.