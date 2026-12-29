# Google Play release

Everything needed to put Tide Wars on Google Play.

- [listing.md](listing.md): store listing text, category, contact, graphics list
- [app-content.md](app-content.md): privacy policy, data safety, content rating and audience answers
- [release-notes.txt](release-notes.txt): release notes for the first Play release (500 characters at most)
- [play-upload.md](play-upload.md): automatic upload to internal testing, setup and version codes
- [video-shot-list.md](video-shot-list.md): 30-second store video plan
- [graphics/](graphics): icon, feature graphic, phone screenshots
- Privacy policy: https://nikhil914.github.io/tide-wars/privacy/

## The upload file

Play takes an Android App Bundle (`.aab`), built from the **Android Play** preset in `export_presets.cfg`: Gradle build, AAB, target SDK 36, package `com.redbrickdev.tidewars`. The **Android** preset still builds the sideload APK and is unchanged.

From GitHub: once the upload key is set, every APK workflow run also builds the bundle, uploaded as the `tide-wars-<version>-aab` artifact, and every release (tag push, merged `feature/*` pull request or a run with a tag) attaches `tide-wars-<version>.aab` next to the APK. New releases also go to the internal testing track by themselves once [play-upload.md](play-upload.md) is set up. Until the key is set, a manual run (Actions > **APK** > **Run workflow**) only checks that the bundle export works and keeps no bundle.

To make a new Play build, raise `config/version`, add `docs/release-notes/v<version>.md`, then run the workflow on `main` with the tag `v<version>` and the debug box unticked. A run without a tag names its bundle `<version>-dev`; do not upload that one, because it uses up the version code of the real release.

Locally:

```sh
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/to/tide-wars-upload.jks
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=<key alias>
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=<keystore password>
GODOT=~/godot/godot tools/build_release.sh      # tests, then build/tide-wars.aab
```

`PLAY_BUILD=check tools/build_release.sh` runs the same signed export with a throwaway key to check that it works, then deletes the bundle and the key. Never upload a bundle signed with any key other than the real upload key: the first upload fixes the key for good.

The version name is `config/version` in `project.godot`. The version code is derived from it (1.14.1 becomes 11401), so every Play upload needs a higher `config/version` than the last one.

## The upload key

Created on 22 December 2026 and stored in the four secrets below. The steps stay here in case it ever has to be replaced. One key does both jobs: it signs the APK on GitHub and is the Play **upload key** for the bundle.

1. On your own PC (keytool asks for the password, so it is never written down):

   ```sh
   keytool -genkeypair -v -keystore tide-wars-upload.jks -storetype PKCS12 -alias tidewars -keyalg RSA -keysize 2048 -validity 10000
   base64 -w0 tide-wars-upload.jks > tide-wars-upload.b64
   ```

   In Windows PowerShell, replace the second line with:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\tide-wars-upload.jks")) | Set-Content -NoNewline tide-wars-upload.b64
   ```

   Keep both files out of the repository, and delete the `.b64` file once the secret is saved.

   Use the same password for the key as for the keystore (PKCS12 does this by default). Godot signs the bundle with one password.
2. Repo Settings > Secrets and variables > **Actions** (builds cannot read secrets saved under Agents or Codespaces): `RELEASE_KEYSTORE_BASE64` (the text in `tide-wars-upload.b64`), `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS` (`tidewars`), and `RELEASE_KEY_PASSWORD` set to the same password. The bundle step stops if the two passwords differ.
3. Back up the `.jks` file and its password outside the repo. Losing the upload key means asking Google support to reset it.

The APK signed with this key will not install over an earlier debug or temporary-key APK: uninstall that one first.

The APK workflow sets `config/version` from the release tag, so the Play version code follows the tag too (v1.15.0 becomes 11500).

## Steps in Play Console

These need you, in the browser. Do them in order.

1. [ ] **Back up the upload key.** Keep the `.jks` file and its password somewhere safe outside this repository.
2. [ ] **Get the bundle.** Download `tide-wars-<version>.aab` from the newest [release](https://github.com/nikhil914/tide-wars/releases). Do not use v1.14.1, which has no bundle and an APK signed with a temporary key.
3. [ ] **Create app.** Name "Tide Wars: Beach Tactics", package `com.redbrickdev.tidewars` if asked, default language English (United States), type Game, Free. Accept the declarations and the Play App Signing terms.
4. [ ] **App content.** Fill in each section from [app-content.md](app-content.md).
5. [ ] **Store settings.** Category Strategy, the tags and the contact details from [listing.md](listing.md). The contact email is redbrickdev914@gmail.com, shown publicly and used for player feedback. The privacy policy names the same address.
6. [ ] **Store listing.** Text from [listing.md](listing.md). From [graphics/](graphics): `icon-512.png`, `feature-graphic.png`, then `screenshot-1` to `screenshot-7` in order.
7. [ ] **Closed test.** Testing > Closed testing > create a track and a release. Accept Play App Signing (Google keeps the app signing key; the first bundle sets your upload key). Upload the `.aab`, paste [release-notes.txt](release-notes.txt), pick countries, add at least 15 testers, roll out and share the opt-in link.
   - Personal accounts created after 13 November 2023: at least 12 testers have to stay opted in for 14 days in a row, so 15 leaves room for some to drop out. Internal testing does not count. Ask them to play.
   - Other accounts can skip to step 9.
8. [ ] **Apply for production.** After the 14 days: Dashboard > Apply for production access, and answer the questions about the test.
9. [ ] **Production release.** Production > Create new release, the same or a newer `.aab`, [release-notes.txt](release-notes.txt), countries, send for review.

## Checks before each upload

- `config/version` is higher than the last uploaded version, so the version code is too.
- The bundle is signed with the upload key: `keytool -printcert -jarfile tide-wars-<version>.aab` shows `O=Red Brick Dev`.
- If anything adds network access, ads or analytics, update [app-content.md](app-content.md), the Data safety form and the privacy policy first.

## In-app updates

From 1.15.0 a copy installed from Play offers newer versions on the title screen. Players on older versions see nothing until they have 1.15.0.

- **Priority.** Each release has an `inAppUpdatePriority` from 0 to 5, 0 by default. It is set only through the [Play Developer API](https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks) when the release is rolled out, not in Play Console, and can't be changed afterwards. From 4 up, the update opens on Google Play's full screen instead of the game's own sheet.
- **To test**, use two Play builds signed the same way, the second with a higher version code. A sideloaded APK never sees an update.
  1. Install 1.15.0 from internal testing or internal app sharing.
  2. Publish a later version to the same track.
  3. Open the old build and try Update, Later, closing Play's dialog, no connection, and closing the game mid-download. Then open a beach and check that nothing pops up until you are back on the title screen.

## Play rules checked

Checked on 22 December 2026.

| Rule | Tide Wars | Source |
| --- | --- | --- |
| New apps target Android 16 (API 36) since 31 August 2026 | Target SDK 36 | [Target API level](https://developer.android.com/google/play/requirements/target-sdk) |
| 16 KB memory pages, since 1 November 2025 | 64-bit libraries aligned to 16 KB | [16 KB pages](https://android-developers.googleblog.com/2025/05/prepare-play-apps-for-devices-with-16kb-page-size.html) |
| Android App Bundle | `.aab` from the Android Play preset | [Create a release](https://support.google.com/googleplay/android-developer/answer/9859348) |
| Icon 512 x 512, 32-bit PNG. Feature graphic 1024 x 500 and 2 to 8 screenshots, without alpha | All in graphics/ | [Preview assets](https://support.google.com/googleplay/android-developer/answer/9866151) |
| Name 30, short description 80, full description 4000 characters | Within limits | [Store listing](https://support.google.com/googleplay/android-developer/answer/9859152) |
| Release notes up to 500 characters | Within limit | [Create a release](https://support.google.com/googleplay/android-developer/answer/9859348) |
| Privacy policy on the listing and inside the app, for every app | Public page, and Settings > Credits and privacy | [User data](https://support.google.com/googleplay/android-developer/answer/10144311) |
| Data safety form, also when nothing is collected | Answers ready | [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469) |
| Target audience matches the app and its listing | 13 and over, see app-content.md | [Target audience](https://support.google.com/googleplay/android-developer/answer/9867159) |
| Financial and health declarations, for every app | Answers ready | [Financial](https://support.google.com/googleplay/android-developer/answer/13849271), [Health](https://support.google.com/googleplay/android-developer/answer/14738291) |
| Closed test for new personal accounts | Step 7 | [Testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465) |
