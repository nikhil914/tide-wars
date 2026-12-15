# Tide Wars

Small offline turn-based strategy game for Android, built with Godot 4.6.3.

Two armies meet on a beach. You win by shoving every enemy into the sea. The tide rises every few rounds and floods the low sand, so ground that is safe now may be underwater soon, for both sides.

## How to play

- Tap one of your units to select it.
- Tap a tile to walk there.
- Tap an enemy next to your unit to shove it. A unit pushed onto a flooded tile is gone.
- Tap an enemy with nothing selected to see how far it can walk.
- Undo takes back your last walk, shove or wait, up until you end the turn.
- Wait finishes the selected unit without moving it.
- Press End turn when you're done. The enemy moves, then the round ends and the tide may rise. Any unit left standing on flooded sand is swept away.

Settings has sound, vibration, reduce motion and extra shape cues (stripes on enemy units for players who find the two sides hard to tell apart by colour). Every board tile can be reached with a keyboard, a D-pad or a screen reader.

| Unit | Move | Shove | Notes |
| --- | --- | --- | --- |
| Grunt | 2 | 1 | All-rounder |
| Ram | 1 | 2 | Digs in: a shove moves a Ram one tile at most |
| Runner | 3 | 1 | Fast, easy to push around |

## Project layout

| Path | What lives there |
| --- | --- |
| `rules/` | Game rules with no UI: board, units, tide, levels, computer opponent |
| `view/` | Board rendering and touch input |
| `kit/` | Shared shell: menus, beach map, save data, sound, design tokens (`ui.gd`), icons (`glyph.gd`), all player-facing text (`strings.gd`), font |
| `main.gd`, `main.tscn` | Entry point, wires the game into the shell |
| `tests/unit/` | GUT unit tests |
| `tools/` | Test, build and screenshot scripts |
| `docs/screenshots/` | Screenshots made by `tools/screens.gd` |
| `icon/` | Launcher icons |
| `addons/gut/` | GUT 9.6.1, test framework (not exported) |

## Commands

Both scripts use `godot` from `PATH`; set `GODOT` to use another binary.

```sh
tools/test.sh                          # import, GUT tests, 600-frame headless boot check
GODOT=~/godot/godot tools/test.sh
tools/build_apk.sh                     # unsigned APK at build/tide-wars-unsigned.apk
tools/build_apk.sh debug               # same, debuggable build
```

`tools/test.sh` fails on a failing test and on any `ERROR` or `WARNING` printed during the boot check.

To redraw the screenshots in `docs/screenshots/` (needs a display, or `xvfb-run` on Linux):

```sh
xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 -s tools/screens.gd
```

They use their own save file, so your progress is left alone.

`tools/build_apk.sh` needs the Godot 4.6.3 Android export templates installed (Editor > Manage Export Templates). The `Android` preset uses the prebuilt template, no Gradle build. The output is unsigned; sign it with `zipalign` and `apksigner` before installing.

## CI

- **CI** (`.github/workflows/ci.yml`) runs `tools/test.sh` on pushes to `main` and on pull requests. Changes to docs and Markdown files are skipped.
- **APK** (`.github/workflows/apk.yml`) builds a signed APK. It does not run on normal pushes.

## Getting an APK

Either:

- Go to Actions > APK > Run workflow. Leave the tag empty to just build, or enter a tag like `v1.0.0` to also create a release with that tag. The **debug** box is ticked by default: that builds a debuggable APK signed with a debug key that is kept between runs, so each new debug build installs over the last one. Untick it for a release build.
- Or push a version tag: `git tag v1.0.0 && git push origin v1.0.0`.

Tag pushes always make a release build. Release notes come from `docs/release-notes/<tag>.md` when that file exists.

The APK is attached to the workflow run as an artifact (kept 14 days). Tag builds also create a GitHub release with the APK attached. The version name comes from the tag; the version code is the workflow run number.

### Installing on a phone

1. Download the APK to the phone (from the release, or unzip the workflow artifact).
2. Open it from the Files app or the browser's downloads.
3. When Android asks, allow that app to install unknown apps (Settings > Apps > Special app access > Install unknown apps), then go back and tap Install.

If an older build signed with a different key is installed, uninstall it first.

### Signing

The APK workflow signs with the release key when these repository secrets are set (Settings > Secrets and variables > Actions):

| Secret | Value |
| --- | --- |
| `RELEASE_KEYSTORE_BASE64` | The keystore file, base64 encoded: `base64 -w0 release.keystore` |
| `RELEASE_KEYSTORE_PASSWORD` | Keystore password |
| `RELEASE_KEY_ALIAS` | Key alias |
| `RELEASE_KEY_PASSWORD` | Key password |

Without them the workflow signs with a throwaway key made for that run and prints a warning. That APK installs fine, but the next build will not install over it, so uninstall first. Keep the real keystore backed up outside the repo; an app signed with a lost key cannot be updated.

## Licences

Third-party files are listed in [third_party/LICENSES.md](third_party/LICENSES.md).
