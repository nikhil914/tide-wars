# Store listing text

Paste these into Play Console > Grow users > Store presence > Main store listing.

## App name (max 30)

Tide Wars: Beach Tactics

(24 characters. The launcher label on the phone stays "Tide Wars".)

## Short description (max 80)

Shove the enemy into the sea before the tide takes you. Offline, no ads.

## Full description (max 4000)

Shove the enemy into the sea before the tide takes you.

Tide Wars is a small turn-based tactics game on a beach. Two crews meet on the sand and you win by pushing every enemy into the water. Every few rounds the tide rises and floods the low ground, so the tile that is safe now may be underwater soon, for both sides.

HOW IT PLAYS
- Tap a unit, then tap a tile to walk there.
- Tap an enemy next to your unit to shove it. A unit pushed into the sea is gone.
- End your turn. The enemy moves, then the tide may rise.
- Undo takes back your last move until you end the turn.

WHAT'S INSIDE
- 124 beaches in 16 chapters, each with its own new idea: channels, causeways, cliffs, spring tides, rock pools, mudflats and more.
- Eight unit kinds, from the sturdy Ram to the fast Runner, the Pelican and the Walrus.
- Pick your own crew from beach 9, and rank your units up with perks.
- Five tide powers: Surge, Ebb, Sandbag, Riptide and Shell Shield.
- A daily beach with a streak, and Rising Tide: beaches back to back until one beats you.
- Three stars to earn on every beach.

PLAY YOUR WAY
- No ads and no in-app purchases.
- Works offline. No account needed.
- Settings for sound, vibration, reduced motion and extra shape cues for players who find the two sides hard to tell apart by colour.
- Every tile can be reached with a keyboard, a D-pad or a screen reader.

Read the tide, hold the high sand, and send them for a swim.

## Category and tags

- App or game: Game
- Category: Strategy
- Tags (up to 5, picked from the list in the console): Strategy, Tactics, Puzzle. Three that fit are better than five that nearly do. "Turn-based strategy", "Offline" and "Single player" are not in the [published tag list](https://www.apptweak.com/en/aso-blog/complete-list-of-available-google-play-store-tags); the console has the final say.

## Contact details

- Email: your developer contact email (required, shown publicly)
- Website (optional): https://github.com/nikhil914/tide-wars. Leave it out if the repository becomes private.
- Privacy policy URL: https://nikhil914.github.io/tide-wars/privacy/

## Graphics (in graphics/)

| Asset | File | Play spec |
| --- | --- | --- |
| App icon | icon-512.png | 512 x 512, 32-bit PNG |
| Feature graphic | feature-graphic.png | 1024 x 500, no alpha |
| Phone screenshots | screenshot-1 to 7 | 1080 x 1920, 9:16, 24-bit PNG without alpha (2 to 8 needed) |

Screenshot 1 shows a move mid-game; keep it first. The screenshots come from `tools/screens.gd` at 1080x1920 (it writes into `docs/screenshots/`, so run it on a copy or move the files after). It saves PNGs with an alpha channel, which Play does not accept, so convert them to RGB before uploading:

```sh
godot --headless --path . --import
xvfb-run -a ~/godot/godot --path . --rendering-driver opengl3 --resolution 1080x1920 -s tools/screens.gd
```
