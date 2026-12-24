# Openly for Android

A native app written in Flutter with everything the site has for its users: openings with search,
map and calendar, the person's list with steps, notes and letters, the AI assistant, CV, community,
questions, guides and profile. The admin pages and the student section are only on the site.

- It uses the site's database and accounts. `lib/data/section.dart` lists the tables.
- Everything shown is kept on the phone (`lib/data/store.dart`). Changes made without internet are
  shown at once and wait in a queue until the server can be reached.
- Without an account the list, notes and letters stay on the phone; signing in moves them.
- Reminders before a deadline are sent by the phone itself.
- News about openings also comes from the phone (`NewOpenings.kt`): every six hours it reads the public list and tells
  about new ones on the person's interests, between 9 and 21 o'clock. There is no push server to run.
- "Sənədlərim" (`lib/data/documents.dart`) keeps files in the app's private folder; nothing is sent to the server.
  `DocumentsFolder.kt` shows them in the phone's own file chooser, so web forms can take them. Removing the app removes them.
- Story pictures (`lib/ui/story.dart`, 1080 × 1920) are drawn from the opening's own facts. The test
  "Sən hansı könüllüsən?" (`src/content/quiz.ts`) is shared with the site's `/test`.
- The map is drawn from `assets/world.json` (made by `tool/world.mjs`), so it needs no internet.
- The chat answers from the openings on the phone (`lib/data/chat.dart`, the site has the same templates in
  `src/app/chat/templates.ts`). Only a question no template fits goes to the `ai` server function.
- Deleting the account calls the `account` server function (`supabase/functions/account`).
- Guides, programmes and ready answers are copied from the site:
  `node mobile/tool/content.mjs` after changing them there. Names of kinds and topics repeat
  `src/app/taxonomy.ts` in `lib/data/model.dart`.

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
new tag like `android-v2.3`. The workflow adds `openly.apk` to it.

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
