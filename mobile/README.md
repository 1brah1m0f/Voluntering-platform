# Openly for Android

A native app written in Flutter. It uses the site's database and accounts, and shows nothing of the
site itself: the list of openings, the person's own list with statuses and notes, sign-in, and
deadline reminders that the phone itself sends.

- Without internet it opens with the last list it got.
- Without an account the saved list stays on the phone; signing in moves it to the account.
- Names of kinds, topics and programmes repeat `src/app/taxonomy.ts` and `src/lib/programs.ts`.
  Change them in both places (`lib/model.dart` here).

## Run it

    cd mobile
    flutter run --dart-define-from-file=../.env.local

The file needs the site's `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. Without one,
`bash tool/site_env.sh .env` reads the same public values from the live site.

    flutter test                                  # checks
    flutter test --tags screens --run-skipped     # pictures of the screens in build/screens

## Build and release

Every push that touches `mobile/` tests the app, builds it and uses it on an emulator: Actions →
Android app → the run → Artifacts.

To publish, raise `version` in `pubspec.yaml`, then GitHub → Releases → Draft a new release, with a
new tag like `android-v2.1`. The workflow adds `openly.apk` to it.

## Signing key

Without a key every build is signed with a different test key: a phone only installs the next
version after the old one is removed, and Google Play doesn't take it. Keep a copy of the key
outside GitHub, it can't be replaced.

    keytool -genkeypair -v -keystore openly.keystore -alias openly -keyalg RSA -keysize 2048 -validity 10000

Repository → Settings → Secrets and variables → Actions → Secrets:

- `ANDROID_KEYSTORE_BASE64`: output of `base64 -w0 openly.keystore`
- `ANDROID_KEYSTORE_PASSWORD`: the password

The run then also has `openly-google-play.aab`.

## Sign-in with Google

The app opens Google in the browser. Supabase returns to `https://www.openlyapply.com/app-login`
(`public/app-login.html` of the site), and that page hands the answer to the app. It needs no
settings beyond the site's own Google sign-in.
