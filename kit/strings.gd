class_name Strings
extends RefCounted
## Every piece of player-facing text, kept in one place for translation.
## Level names and level tips stay with the level data in rules/.

const PLAY: String = "Play"
const CONTINUE: String = "Continue"
const RESUME: String = "Resume"
const SETTINGS: String = "Settings"
const HELP: String = "How to play"
const BACK: String = "Back"
const LEVELS: String = "Beaches"
const STARS_TOTAL: String = "%d of %d stars"
const STARS_SHORT: String = "%d/%d"
const CHAPTER_PROGRESS: String = "%d / %d cleared"
const LEVEL_LOCKED: String = "Locked. Win the beach before it to open it."
const LEVEL_A11Y: String = "Beach %d, %s, %d of 3 stars"
const LEVEL_A11Y_LOCKED: String = "Beach %d, locked"

const QUIT_TITLE: String = "Leave %s?"
const KEEP_PLAYING: String = "Keep playing"
const QUIT: String = "Quit"

const SOUND: String = "Sound"
const VIBRATION: String = "Vibration"
const REDUCE_MOTION: String = "Reduce motion"
const PATTERNS: String = "Extra shape cues"
const PATTERNS_NOTE: String = "Stripes on enemy units, for telling the armies apart without colour."
const SIMPLE_BOARD: String = "Flat board"
const SIMPLE_BOARD_NOTE: String = "Draws the beach flat, as in earlier versions. Easier on older phones."
const ON: String = "On"
const OFF: String = "Off"
const RESTART_TIPS: String = "Show tips again"
const TIPS_RESET: String = "Tips will show again"
const CREDITS: String = "Credits and privacy"
const VERSION: String = "%s %s"

const CREDITS_TITLE: String = "Credits and privacy"
const PRIVACY_TITLE: String = "Privacy policy"
const PRIVACY_TEXT: String = "Tide Wars works fully offline. It has no ads, no accounts and no tracking, and it never uses the network. Your progress and settings are saved only on this device."
const PRIVACY_LINK: String = "Open the full policy"
const PRIVACY_URL: String = "https://nikhil914.github.io/tide-wars/privacy/"

const WIN_HEAD: String = "Beach taken!"
const LOSE_HEAD: String = "The sea won this one"
const NEXT: String = "Next beach"
const RETRY: String = "Try again"
const MAP: String = "Beaches"
const ALL_CLEAR: String = "Every beach is yours. Go back for any stars you missed."
const STAR_RULE: String = "3 stars: lose no units. Each unit lost costs a star."

const HINT_DISMISS: String = "Got it"
const TIP: String = "Tip"

# Tide Wars
const TAGLINE: String = "Shove the enemy into the sea before the tide takes you."
const YOUR_TURN: String = "Your turn"
const ENEMY_TURN: String = "Enemy turn"
const ROUND: String = "Round %d of %d"
const TIDE_STEADY: String = "Tide %d, steady"
const TIDE_RISES_IN: String = "Tide %d, rises in %d rounds"
const TIDE_FALLS_IN: String = "Tide %d, falls in %d rounds"
const TIDE_RISES_NOW: String = "Tide %d, rises after this round"
const TIDE_FALLS_NOW: String = "Tide %d, falls after this round"
const TIDE_ROSE: String = "The tide rises"
const TIDE_FELL: String = "The tide falls"
const UNDO: String = "Undo"
const WAIT: String = "Wait"
const END_TURN: String = "End turn"
const PLAN_SHOW: String = "Show the rival's plan"
const PLAN_HIDE: String = "Hide the rival's plan"
const PLAN_SAFE: String = "Rival's plan: you lose nobody"
const PLAN_LOSS_ONE: String = "Rival's plan: you lose 1 unit"
const PLAN_LOSS_MANY: String = "Rival's plan: you lose %d units"
const PLAN_WALK: String = "plans to go to row %d, column %d"
const PLAN_HIT: String = "about to be moved by the rival"
const PLAN_LOST: String = "lost if you end the turn now"
const PLAN_TIP: String = "Arrows show what the rival will do if you end your turn now. A red ring marks a unit you'd lose. The eye button hides them."
const PULL: String = "Pull"
const PILE: String = "Pile"
const BURST: String = "Burst"
const ALL_MOVED: String = "Everyone has moved"
const ARMIES_A11Y: String = "You have %d units, the enemy has %d"
const TURN_A11Y: String = "%s. %s. %s."
const WIN_SAVED: String = "You kept %d of %d units."
const LOSE_ROUNDS_ONE: String = "Out of rounds. 1 enemy unit was still on the beach."
const LOSE_ROUNDS_MANY: String = "Out of rounds. %d enemy units were still on the beach."
const LOSE_SHOVED: String = "Your last unit was shoved into the sea."
const LOSE_TIDE: String = "The tide swept away your last unit."
const LOST_UNIT: String = "Your %s went into the sea"
const SANK_UNIT: String = "Enemy %s went into the sea"
const CELL_A11Y: String = "Row %d, column %d, %s"
const GROUND_ROCK: String = "rock"
const GROUND_SEA: String = "sea"
const GROUND_SAND: Array[String] = ["", "low sand", "middle sand", "high sand"]
const FLOODS_NEXT: String = "floods when the tide rises"
const YOUR_UNIT: String = "your %s"
const ENEMY_UNIT: String = "enemy %s"
const UNIT_DONE: String = "done"
const CAN_WALK: String = "walk here"
const CAN_LEAP: String = "leap here"
const SHOVES_LINE: String = "shoves %d in a line"
const CAN_SHOVE: String = "shove it %d tiles"
const CAN_SHOVE_ONE: String = "shove it 1 tile"
const CAN_SHOVE_STUCK: String = "shove it, it will not budge"
const CAN_SHOVE_SEA: String = "shove it into the sea"
const SELECTED: String = "selected"
const CAN_PULL: String = "pull it next to you"
const CAN_PILE: String = "pile sand here"
const PILES_LEFT: String = "%d piles of sand left"
const RESTING: String = "resting after a burst"
const PICK_PULL: String = "Tap a unit next to your Crab to pull it."
const PICK_PILE: String = "Tap a tile next to your Pelican to pile sand on it."
const BOARD_A11Y: String = "Beach, %d columns by %d rows"

const UNITS_3D: String = "Grunt (otter): walks 2, shoves 1. Ram (turtle): walks 1, shoves 2 and is only ever pushed 1. Runner (sandpiper): walks 3, shoves 1. Your crew wears sun hats; the rival crew has fin crests."
const POWERS_TITLE: String = "Rock pool units"
const POWERS: String = "Crab: walks 2, can't shove. Pull steps it back a tile and drags a unit next to it along. Pelican: walks 2, can't shove. Pile raises a tile next to it by one step, three times a beach. Puffer: walks 1, shoves 1. Burst shoves every unit next to it one tile, yours too, then it rests a round."
const MUDFLAT_TITLE: String = "Mudflat units"
const MUDFLAT: String = "Mudskipper: walks 2, shoves 1. It can leap instead of walking: exactly two tiles in a straight line, over a unit, a rock or the water, onto dry sand at any height. Ringed tiles are leaps. Walrus: walks 1, shoves 1, and shoves the whole line, so every unit behind the one it hits moves a tile too. A rock or a steep step at the end stops the line."

const CREW_TITLE: String = "Pick your crew"
const CREW_NOTE: String = "Each beach gives you its own crew and 1 spare point. Win beaches to unlock more kinds."
const CREW_POINTS: String = "%d of %d points"
const CREW_OVER: String = "Too many points. Swap a unit for a cheaper one."
const CREW_START: String = "Start"
const CREW_RESET: String = "Beach crew"
const CREW_PREV: String = "Previous unit for spot %d"
const CREW_NEXT: String = "Next unit for spot %d"
const CREW_COST: String = "%d pt"
const CREW_ROW_A11Y: String = "Spot %d: %s, %s, %d points"
## Short role per unit kind, in TideUnit.Kind order. Filled with walk, shove and piles of sand.
const CREW_ROLES: Array[String] = [
	"Walks %d, shoves %d",
	"Walks %d, shoves %d, hard to push",
	"Walks %d, shoves %d",
	"Walks %d, pulls a unit",
	"Walks %d, %d piles of sand",
	"Walks %d, bursts to shove %d all around",
	"Walks %d, shoves %d, leaps 2 tiles",
	"Walks %d, shoves a whole line",
]
const CREW_RANK_NEXT: String = "Rank %d, %d XP to rank %d"
const CREW_RANK_TOP: String = "Rank %d, top rank"
const RANK_UP: String = "%s reached rank %d: %s."
const PERK_TEXT: Dictionary = {
	"move": "walks 1 more tile",
	"force": "shoves 1 more tile",
	"steady": "a shove moves it 1 tile at most",
	"anchor": "shoves can't move it",
	"pile": "1 more pile of sand",
	"quick": "bursts again without resting",
}
const RANKS_HELP_TITLE: String = "Ranks"
const RANKS_HELP: String = "Each kind in your crew earns XP: 1 for every enemy it sends into the sea and 1 for every one still standing on a beach you win. At 6, 18 and 40 XP it reaches ranks 2, 3 and 4 and gains a perk, such as walking or shoving 1 tile further. Ranks count from beach 9."
const TIDE: String = "Tide"
const TIDE_A11Y: String = "Tide powers"
const POWER_NAMES: Dictionary = {
	"surge": "Surge", "ebb": "Ebb", "sandbag": "Sandbag", "riptide": "Riptide", "shield": "Shell Shield",
}
const POWER_TEXT: Dictionary = {
	"surge": "The tide comes in 1 step higher when this round ends.",
	"ebb": "The tide comes in 1 step lower when this round ends.",
	"sandbag": "Raise any sand tile by 1 step.",
	"riptide": "Drag an enemy 1 tile toward the lowest ground next to it.",
	"shield": "One of your units can't be shoved until the round ends.",
}
const PICK_POWER: Dictionary = {
	"sandbag": "Tap a tile to raise it.",
	"riptide": "Tap an enemy to drag it.",
	"shield": "Tap one of your units to shield it.",
}
const POWER_BUTTON: String = "%s  %d"
const POWER_USED: String = "%s used."
const POWER_TARGET: String = "pick for %s"
const SHIELDED: String = "shielded"
const SHELLS: String = "%d Shells"
const SHELLS_EARNED: String = "+%d Shells"
const POWERS_HEAD: String = "Tide powers"
const POWERS_NOTE: String = "You bring 2. Tap another to swap it in. Each can be used as many times per beach as its level."
const POWER_ROW: String = "%s, level %d"
const POWER_BRING: String = "Bring %s"
const POWER_BROUGHT: String = "%s, brought"
const POWER_UPGRADE: String = "Level %d for %d"
const POWER_UPGRADE_A11Y: String = "Raise %s to level %d for %d Shells"
const POWER_TOP: String = "Top level"
const POWERS_HELP_TITLE: String = "Tide powers"
const POWERS_HELP: String = "From beach 9 you can bend the sea. Surge and Ebb push the next tide up or down a step, Sandbag raises a tile, Riptide drags an enemy toward low ground, and Shell Shield keeps a unit from being shoved for the round. Using one doesn't use up a unit's turn. Bring 2 into a beach from the crew sheet. Every beach pays Shells, which raise a power's level and with it how often you can use it."
const DAILY: String = "Daily beach"
const DAILY_A11Y: String = "Daily beach, %s"
const DAILY_TODAY: String = "Won today"
const DAILY_STREAK: String = "%d-day streak"
const DAILY_WON: String = "Daily beach: +%d Shells, %d-day streak."
const RISING: String = "Rising Tide"
const RISING_BEST: String = "Best %d"
const RISING_A11Y: String = "Rising Tide, best %d waves"
const WAVE_TITLE: String = "Wave %d"
const WAVE_CLEARED: String = "Wave %d cleared"
const RISING_NEXT: String = "Next wave"
const RISING_OVER: String = "The tide won"
const RISING_REACHED: String = "You cleared %d waves. Best: %d."
const RISING_TIDE_UP: String = "Next wave: the tide runs %d step higher."
const NEW_RUN: String = "New run"
const MODES_HELP_TITLE: String = "Daily beach and Rising Tide"
const MODES_HELP: String = "Once you win beach 9, the title screen offers two more ways to play. The daily beach is picked from the date; your first win each day pays 60 Shells, plus 10 for each day of your streak. Rising Tide sends you through beaches you have won, one after another, until one beats you. Every 3 waves the tide runs a step higher."
const PLAN_HELP_TITLE: String = "The rival's plan"
const PLAN_HELP: String = "From beach 2, arrows show what the rival will do if you end your turn now. Violet arrows are walks. Orange and red arrows are shoves and pulls, red when they end in the sea. A red ring marks a unit of yours that would be lost, a gold ring an enemy the tide would take. Every move you make changes the plan, so try one, look, and undo it if you don't like it. The eye button hides the arrows."
const CREW_HELP_TITLE: String = "Your crew"
const CREW_HELP: String = "From beach 9 you pick who stands on each of your starting tiles. Grunt and Runner cost 1 point, Walrus 3, the rest 2. You get the beach's own crew plus 1 spare point, and any kind you have fielded on a beach you won."

const HELP_CARDS: Array[Dictionary] = [
	{"title": "Win", "text": "Shove every enemy unit into the sea before the rounds run out."},
	{"title": "Move and shove", "text": "Tap your unit, then a lit tile to walk there. Tap an enemy next to it to shove. The arrow shows where the enemy lands; red means into the sea."},
	{"title": "The tide", "text": "Every round the tide may rise or fall. Tiles with wave lines flood next. A unit left on flooded sand is swept away, yours or theirs."},
	{"title": "Units", "text": "Grunt (circle): walks 2, shoves 1. Ram (square): walks 1, shoves 2 and is only ever pushed 1. Runner (diamond): walks 3, shoves 1. Crab (wide oval), Pelican (triangle), Puffer (spiky ball), Mudskipper (star) and Walrus (big circle with tusks) have powers, below."},
	{"title": POWERS_TITLE, "text": POWERS},
	{"title": MUDFLAT_TITLE, "text": MUDFLAT},
	{"title": "Rocks", "text": "Rocks never flood and stop a shove dead."},
	{"title": PLAN_HELP_TITLE, "text": PLAN_HELP},
	{"title": CREW_HELP_TITLE, "text": CREW_HELP},
	{"title": RANKS_HELP_TITLE, "text": RANKS_HELP},
	{"title": POWERS_HELP_TITLE, "text": POWERS_HELP},
	{"title": MODES_HELP_TITLE, "text": MODES_HELP},
	{"title": "Stars", "text": "Win to earn a star. Lose no units for all three."},
	{"title": "Buttons", "text": "Undo takes back your last move this turn. Wait ends one unit's turn. End turn hands over to the enemy."},
]
