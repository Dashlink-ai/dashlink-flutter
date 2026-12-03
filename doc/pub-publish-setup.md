# pub.dev publish setup (`dashlink`)

One-time setup. Use the Dashlink engineering pub.dev account (not a personal login) for tokens.

## 1. pub.dev account and verified publisher (`dashlink.ai`)

The [package page](https://pub.dev/packages/dashlink) shows **Publisher: dashlink.ai** only after two pub.dev steps (not something in `pubspec.yaml`).

1. Sign in at [pub.dev](https://pub.dev/) with the Google account that **owns** the domain property **`dashlink.ai`** in [Google Search Console](https://search.google.com/search-console) (domain property, not URL-prefix only).
2. [Create publisher](https://pub.dev/create-publisher): domain **`dashlink.ai`** → **Start verification** → confirm.
3. [Transfer `dashlink`](https://pub.dev/packages/dashlink/admin) → **Package ownership** → move to publisher **`dashlink.ai`** (irreversible; uploaders become publisher members only).
4. On [publisher admin](https://pub.dev/publishers/dashlink.ai/admin), set public contact to **engineering@dashlink.ai** and invite other members if needed.

If create publisher fails, fix Search Console ownership first (the same Google user must be verifier or an **Owner** on the **`dashlink.ai`** domain property).

## 2. Automated publishing (recommended)

After the first version exists on pub.dev, enable **publishing from GitHub Actions** on the package admin page ([sign in](https://pub.dev/) first):

1. Open **Admin** → **Automated publishing** for package `dashlink`.
2. Repository: `Dashlink-ai/dashlink-flutter`, workflow: `pub-publish.yml`, tag pattern: `{{version}}` (bare `1.0.2` tags).
3. Save. Tag pushes then use OIDC via `dart-lang/setup-dart` (no long-lived token).

## 3. Upload token (optional fallback)

1. Sign in at [pub.dev](https://pub.dev/), then open account **Admin** / token UI (shown after login).
2. Create an upload token scoped to publish **`dashlink`**.
3. Copy the token once; store only in GitHub Secrets as `PUB_TOKEN` (used when OIDC is not configured).

Configure locally for manual publish:

```bash
dart pub token add https://pub.dev --env-var PUB_TOKEN
export PUB_TOKEN='…'
```

## 4. Workflow

[`.github/workflows/pub-publish.yml`](../.github/workflows/pub-publish.yml) calls `dart-lang/setup-dart/.github/workflows/publish.yml@v1` (OIDC). Tag pattern on pub.dev must be bare `{{version}}` (e.g. tag `1.0.2`).

Optional: add repo secret `PUB_TOKEN` only if you use a custom publish step instead of the Dart reusable workflow.

## 5. First publish

pub.dev rejects **OIDC / GitHub Actions** for a package that does not exist yet (`Only users are allowed to upload new packages`). The first `1.0.2` upload must be from a signed-in **user** account (browser or local CLI with an upload token).

After `dashlink` exists on pub.dev, enable automated publishing (step 2) and use tag-driven workflows for `1.0.3+`.

One-time local publish (upload token or browser OAuth):

```bash
git checkout 1.0.2
flutter pub get
flutter pub publish -f
```

After **`dashlink`** exists on pub.dev, tag pushes run [`.github/workflows/pub-publish.yml`](../.github/workflows/pub-publish.yml) with `PUB_TOKEN`.

Verify:

```bash
curl -sS https://pub.dev/api/packages/dashlink | jq '.latest.version'
```