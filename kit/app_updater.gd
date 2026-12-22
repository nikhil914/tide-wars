class_name AppUpdater
extends RefCounted
## Where an app update stands, for the home screen to act on. This base never finds one:
## it stands in for the store on builds that didn't come from Google Play.

signal changed

enum State { NONE, AVAILABLE, DOWNLOADING, READY_TO_INSTALL, FAILED }

const LATER_SECONDS: int = 3 * 24 * 60 * 60
const URGENT_PRIORITY: int = 4

var state: State = State.NONE
## Version code of the update.
var version: int = 0
## True if the update is urgent and runs on Google Play's own full screen.
var immediate: bool = false


static func create() -> AppUpdater:
	if Engine.has_singleton(PlayUpdater.SINGLETON):
		return PlayUpdater.new(Engine.get_singleton(PlayUpdater.SINGLETON))
	return AppUpdater.new()


## Asks the store for news. The answer comes later through changed.
func check() -> void:
	pass


func start() -> void:
	pass


## Installs a downloaded update. The game closes and opens again.
func restart() -> void:
	pass


static func wants_immediate(priority: int, immediate_allowed: bool) -> bool:
	return priority >= URGENT_PRIORITY and immediate_allowed


## False while a version is put off: for 3 days after Later, unless a newer one is out.
static func is_due(version_code: int, later_version: int, later_at: int, now: int) -> bool:
	if version_code > later_version:
		return true
	# A clock set back would hide the update for longer than 3 days.
	return now < later_at or now - later_at >= LATER_SECONDS
