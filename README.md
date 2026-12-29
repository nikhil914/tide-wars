# Tide Wars

Small offline turn-based strategy game for Android, built with Godot 4.6.3.

Two armies meet on a beach. You win by shoving every enemy into the sea. The tide rises every few rounds and floods the low sand, so ground that is safe now may be underwater soon, for both sides.

## How to play

- Tap one of your units to select it.
- Tap a tile to walk there.
- Tap an enemy next to your unit to shove it. A unit pushed onto a flooded tile is gone.
- Tap an enemy with nothing selected to see how far it can walk.
- From beach 2, arrows show what the enemy will do if you end your turn now: violet for walks, orange for shoves, red for shoves into the sea. A red ring marks a unit you would lose. Every move you make updates them, and the eye button hides them.
- Undo takes back your last walk, shove or wait, up until you end the turn.
- Wait finishes the selected unit without moving it.
- Press End turn when you're done. The enemy moves, then the round ends and the tide may rise. Any unit left standing on flooded sand is swept away.

Leave a beach half way, or close the game, and Resume on the title screen picks it up from your last move.

Settings has sound, vibration, reduce motion and extra shape cues (stripes on enemy units for players who find the two sides hard to tell apart by colour). Every board tile can be reached with a keyboard, a D-pad or a screen reader.

| Unit | Move | Shove | Notes |
| --- | --- | --- | --- |
| Grunt | 2 | 1 | All-rounder |
| Ram | 1 | 2 | Digs in: a shove moves a Ram one tile at most |
| Runner | 3 | 1 | Fast, easy to push around |

## Your crew

From beach 9 on, a crew sheet opens before the beach. Each of your starting tiles can hold any unit kind you have unlocked, within a points budget: Grunt and Runner cost 1, Walrus 3, the rest 2. The budget is the beach's own crew plus 1 spare point, so the beach as designed always fits. A kind unlocks once it has been in your crew on a beach you won. The crew you pick is saved per beach and used again on Try again. The first eight beaches keep their fixed crews. Rules live in `rules/tide_squad.gd`.

Each kind in your crew also earns XP: 1 for every enemy it sends into the sea and 1 for every one still standing on a beach you win. At 6, 18 and 40 XP it reaches ranks 2, 3 and 4, each with a perk (`rules/tide_ranks.gd`):

| Unit | Rank 2 | Rank 3 | Rank 4 |
| --- | --- | --- | --- |
| Grunt | +1 walk | +1 shove | Steady |
| Ram | +1 walk | +1 shove | Anchored |
| Runner | Steady | +1 shove | +1 walk |
| Crab | +1 walk | Steady | +1 walk |
| Pelican | +1 pile | +1 walk | +1 pile |
| Puffer | +1 walk | No rest after a burst | Steady |
| Mudskipper | +1 walk | Steady | +1 shove |
| Walrus | +1 walk | Steady | +1 walk |

Steady: a shove moves it 1 tile at most. Anchored: shoves don't move it, though a Walrus line still does. Ranks apply from beach 9; enemies stay at rank 1.

## Tide powers

From beach 9 you also bring two tide powers into each beach (`rules/tide_powers.gd`). Using one doesn't use a unit's turn and can be undone.

| Power | Opens | What it does |
| --- | --- | --- |
| Surge | Beach 9 | The tide comes in 1 step higher when this round ends |
| Ebb | Beach 17 | The tide comes in 1 step lower when this round ends |
| Sandbag | Beach 25 | Raise any sand tile by 1 step |
| Riptide | Beach 41 | Drag an enemy 1 tile toward the lowest ground next to it |
| Shell Shield | Beach 57 | One of your units can't be shoved until the round ends |

A power has as many uses per beach as its level, 1 to 3. Levels cost 100 and 250 Shells. Every beach pays Shells: 40 plus 10 a star on the first win, 10 on a replay, 5 on a loss.

## Daily beach and Rising Tide

Once a beach past the first eight is won, the title screen offers two more modes (`rules/tide_daily.gd`). The daily beach is picked from the date among the beaches open that day and kept for the day; the first win each day pays 60 Shells plus 10 per day of the streak, up to 100. Rising Tide plays beaches already won in a seeded random order until one is lost; the tide runs one step higher every 3 waves, up to 2 steps, and never floods the top sand. Stars aren't changed by Rising Tide; XP and Shells are earned as usual.

## Beaches

There are 124 beaches in 16 chapters. Each chapter brings one new idea and teaches it on its first beach, then gets harder towards its end:

| Beaches | Chapter | New idea |
| --- | --- | --- |
| 1-4 | Calm Shallows | Walking, shoving, the tide, Rams and Runners |
| 5-8 | Rough Water | Rocks, spring tides, tides that fall again |
| 9-16 | Tidal Channels | A strip of sea across the beach, crossed at low fords |
| 17-24 | Causeways | Two islands joined by low sand that floods |
| 25-32 | Cliff Coves | Drops two steps high: no climbing up, no shoving up |
| 33-40 | Breakwater Bay | Rock gardens and Ram-heavy armies |
| 41-48 | Choppy Bay | Tides that turn every round or two |
| 49-56 | Moon Tides | Spring tides on every beach |
| 57-64 | Sandpiper Coast | Bigger beaches and Runner raids |
| 65-72 | Outnumbered | The enemy brings more units than you |
| 73-80 | Storm Surge | High, fast tides and fewer rounds |
| 81-88 | Iron Reef | Walls of Rams on cliffs and rock |
| 89-96 | The Long Ebb | Everything at once |
| 97-100 | The Last Tide | The hardest four |
| 101-112 | Rock Pools | Crabs that pull, Pelicans that pile sand, Puffers that burst |
| 113-124 | Mudflats | Mudskippers that leap, Walruses that shove a whole line |

The first eight beaches are written by hand in `rules/tide_levels.gd`. Beaches 9 to 124 live in `rules/tide_campaign_data.gd`, which `tools/make_campaign.gd` writes from a fixed seed per beach. The tool only keeps a beach when the computer, playing your side, wins it, when most runs with the units taken in a shuffled order also win, and when ending every turn without moving loses. Of the beaches that pass, it keeps the one closest to that beach's place on the difficulty curve. Chapter themes, beach names and tips are written out in the tool.

## Project layout

| Path | What lives there |
| --- | --- |
| `rules/` | Game rules with no UI: board, units, tide, beaches and chapters, computer opponent |
| `view/` | Board rendering and touch input |
| `kit/` | Shared shell: menus, beach map, save data, sound, design tokens (`ui.gd`), icons (`glyph.gd`), all player-facing text (`strings.gd`), font |
| `main.gd`, `main.tscn` | Entry point, wires the game into the shell |
| `tests/unit/` | GUT unit tests |
| `art/` | Pictures used in the menus. `tools/export_art.py` and `tools/make_icon.py` make them, the launcher icons and the store graphics from `art/source/` |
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

To check every beach, or rebuild beaches 9 to 100 (about half an hour on four cores):

```sh
godot --headless --path . -s tools/balance.gd
for r in "9 31" "32 54" "55 77" "78 100"; do set -- $r
  godot --headless --path . -s tools/make_campaign.gd -- --from $1 --to $2 --out /tmp/part_$1.jsonl &
done; wait
godot --headless --path . -s tools/make_campaign.gd -- --merge /tmp/part_9.jsonl /tmp/part_32.jsonl /tmp/part_55.jsonl /tmp/part_78.jsonl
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
- **APK** (`.github/workflows/apk.yml`) builds a signed APK. It runs when a `feature/*` pull request is merged into `main`, on version tags and by hand. It does not run on other pushes.

## Getting an APK

Either:

- Go to Actions > APK > Run workflow. Leave the tag empty to just build, or enter a tag like `v1.0.0` to also create a release with that tag. The **debug** box is ticked by default: that builds a debuggable APK signed with a debug key that is kept between runs, so each new debug build installs over the last one. Untick it for a release build.
- Or push a version tag: `git tag v1.0.0 && git push origin v1.0.0`.

Merging a pull request from a `feature/*` branch into `main` publishes a release by itself. The tag is the `config/version` in `project.godot` when that version has no tag yet, otherwise the next minor version after the newest tag (v1.2.0, then v1.3.0, and so on). It is a release build when the release key secrets are set, otherwise a debug build, so each one installs over the last. Merges from other branches (`fix/*`, `docs/*`) do not publish.

Tag pushes always make a release build. Release notes come from `docs/release-notes/<tag>.md` when that file exists.

The APK is attached to the workflow run as an artifact (kept 14 days). Tag builds also create a GitHub release with the APK attached, plus the Play bundle when the release key is set. The version name comes from the tag; the APK's version code is the workflow run number. The Play bundle's version code comes from the version name instead (see docs/store).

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

## Google Play

The Play Store bundle, listing text, content answers, graphics and the release
checklist are in [docs/store/](docs/store/README.md). The bundle comes from the
**Android Play** preset (Gradle, AAB, target SDK 36) via `tools/build_release.sh`
or the APK workflow, which also sends each new release to internal testing (see
[play-upload.md](docs/store/play-upload.md)). Privacy policy: https://nikhil914.github.io/tide-wars/privacy/

## Licences

Third-party files are listed in [third_party/LICENSES.md](third_party/LICENSES.md).
