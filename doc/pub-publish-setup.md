# pub.dev publish setup (`dashlink`)

One-time setup. Use the Dashlink engineering pub.dev account (not a personal login) for tokens.

## 1. pub.dev account and publisher

1. Sign in at [pub.dev](https://pub.dev/) as **engineering-dashlink** (or the org-linked Google account).
2. Optionally create a **verified publisher** (GitHub org **Dashlink-ai** or domain **dashlink.ai**) so the package lists under your brand.
3. Confirm you can open [publish a new package](https://pub.dev/packages/publish) while signed in.

## 2. Upload token

1. pub.dev → **Admin** → **Authorization: Uploaders** (or **Create token** on the account page).
2. Create a token scoped to publish **`dashlink`** (or full upload if that is the only option).
3. Copy the token once; store only in GitHub Secrets.

Configure locally for manual publish:

```bash
dart pub token add https://pub.dev --env-var PUB_TOKEN
export PUB_TOKEN='…'
```

## 3. GitHub secret

On [Dashlink-ai/dashlink-flutter](https://github.com/Dashlink-ai/dashlink-flutter):

- Settings → Secrets and variables → Actions → **New repository secret**
- Name: `PUB_TOKEN`
- Value: the pub.dev upload token

An org-level `PUB_TOKEN` also works if multiple Flutter packages share one publisher.

## 4. First publish

The **first** version may need a one-time browser or local publish if automation is denied:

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