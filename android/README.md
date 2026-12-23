# Openly for Android

The app is the site, opened full screen by Chrome (a Trusted Web Activity). There is no app code:
a deploy of the site is also an update of the app. A new build is only needed when something in
this folder changes (name, icon, splash screen, shortcuts, Android version).

## Build

Every push that touches `android/` builds it on GitHub: Actions → Android app → the run → Artifacts.

- `openly-test.apk`: install it on a phone to try it. Its key changes on every build, so remove
  the old one first, and Chrome shows an address bar on top.
- `openly-google-play.aab`: for Google Play, once the signing key is set.

Locally: Android Studio, or `./gradlew assembleDebug` with JDK 17 and the Android SDK.

## Release

    git tag android-v1.1 && git push origin android-v1.1

(or GitHub → Releases → Draft a new release with such a tag) builds the app, opens it on an emulator and, if that works, puts `openly.apk` under Releases with the
text of `RELEASE_NOTES.md`. Raise `versionName` in `app/build.gradle` first.

## Signing key

Google Play accepts updates only with the same key, so keep a copy outside GitHub.

    keytool -genkeypair -v -keystore openly.keystore -alias openly -keyalg RSA -keysize 2048 -validity 10000

Repository → Settings → Secrets and variables → Actions:

- `ANDROID_KEYSTORE_BASE64`: output of `base64 -w0 openly.keystore`
- `ANDROID_KEYSTORE_PASSWORD`: the password

## Removing the address bar

The site has to name the app. Add `public/.well-known/assetlinks.json` with the SHA-256 fingerprint
of the key (`keytool -list -v -keystore openly.keystore`), and, after the first upload, also the one
from Play Console → App integrity → App signing:

    [{
      "relation": ["delegate_permission/common.handle_all_urls"],
      "target": { "namespace": "android_app", "package_name": "com.openlyapply.app", "sha256_cert_fingerprints": ["AA:BB:…"] }
    }]
