# Google Play release

Everything needed to put Tide Wars on Google Play.

- [listing.md](listing.md): store listing text, category, contact, graphics list
- [app-content.md](app-content.md): privacy policy, data safety, content rating and audience answers
- [release.md](release.md): checklist from first build to production
- [video-shot-list.md](video-shot-list.md): 30-second store video plan
- [graphics/](graphics): icon, feature graphic, phone screenshots
- Privacy policy: https://nikhil914.github.io/tide-wars/privacy/

## The upload file

Play takes an Android App Bundle (`.aab`), built from the **Android Play** preset in `export_presets.cfg`: Gradle build, AAB, target SDK 36, package `com.redbrickdev.tidewars`. The **Android** preset still builds the sideload APK and is unchanged.

From GitHub: once the upload key is set, every APK workflow run also builds the bundle, uploaded as the `tide-wars-<version>-aab` artifact, and every release (tag push, merged `feature/*` pull request or a run with a tag) attaches `tide-wars-<version>.aab` next to the APK. Upload that file to Play. Until the key is set, a manual run (Actions > **APK** > **Run workflow**) only checks that the bundle export works and keeps no bundle.

For the first Play build, set the key, then run the workflow on `main` with tag `v1.14.1` and the debug box unticked. A run without a tag names its bundle `<version>-dev`; do not upload that one, because it uses up the version code of the real release.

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

Not created yet. One key does both jobs: it signs the APK on GitHub and is the Play **upload key** for the bundle.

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
2. Repo Settings > Secrets and variables > Actions: `RELEASE_KEYSTORE_BASE64` (the text in `tide-wars-upload.b64`), `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS` (`tidewars`), and `RELEASE_KEY_PASSWORD` set to the same password. The bundle step stops if the two passwords differ.
3. Back up the `.jks` file and its password outside the repo. Losing the upload key means asking Google support to reset it.

The APK signed with this key will not install over an earlier debug or temporary-key APK: uninstall that one first.

The APK workflow sets `config/version` from the release tag, so the Play version code follows the tag too (v1.15.0 becomes 11500).

## Steps in Play Console

These need you, in the browser. Do them in order.

1. **Create app.** Name "Tide Wars: Beach Tactics", default language English (United States), type Game, Free. Accept the declarations.
2. **App content.** Fill in each section with the answers in [app-content.md](app-content.md).
3. **Store listing.** Paste the text from [listing.md](listing.md). Upload the icon, feature graphic and phone screenshots from [graphics/](graphics). Category Strategy, your contact email.
4. **Play App Signing.** Accept the default (Google keeps the app signing key). The first bundle you upload sets the upload key.
5. **Closed test.** Testing > Closed testing > create a track, upload the `.aab`, add at least 15 testers, roll it out and share the opt-in link. Personal developer accounts created after 13 November 2023 need at least 12 testers opted in for 14 days in a row; other accounts can go straight to step 7.
6. **Apply for production.** After the 14 days, Dashboard > Apply for production access.
7. **Production release.** Production > Create new release, upload the latest `.aab`, release notes, countries, send for review.

## Checks before each upload

- Target SDK is 36 (`gradle_build/target_sdk` in the Android Play preset). Expect Play to ask for API 37 from around August 2027.
- `config/version` is higher than the last uploaded version.
- The bundle is signed with the upload key, not the debug key (`keytool -printcert -jarfile tide-wars.aab`).
- If anything adds network access, ads or analytics, update [app-content.md](app-content.md), the Data safety form and the privacy policy first.
