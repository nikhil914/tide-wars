class_name PlayUpdater
extends AppUpdater
## Google Play updates, through the native library in addons/app_update.

const SINGLETON: String = "AppUpdate"

var _play: Object
## A version that was cancelled or failed. It isn't offered again until the next launch.
var _dropped: int = 0


func _init(play: Object) -> void:
	_play = play
	_play.connect("update_found", _on_found)
	_play.connect("update_progress", _on_progress)


func check() -> void:
	_play.call("check")


func start() -> void:
	_play.call("start", immediate)
	# Play's own screen takes over until it reports back.
	_set_state(State.NONE)


func restart() -> void:
	_play.call("complete")


func _on_found(found: String, version_code: int, priority: int, flexible_allowed: bool, immediate_allowed: bool) -> void:
	version = version_code
	immediate = AppUpdater.wants_immediate(priority, immediate_allowed)
	var next: State = State.NONE
	match found:
		"ready":
			next = State.READY_TO_INSTALL
		"downloading":
			# Only an immediate update needs starting again to go on.
			next = State.AVAILABLE if immediate else State.DOWNLOADING
		"available":
			if immediate or flexible_allowed:
				next = State.AVAILABLE
	if next == State.AVAILABLE and version == _dropped:
		next = State.NONE
	_set_state(next)


func _on_progress(progress: String) -> void:
	match progress:
		"downloading":
			_set_state(State.DOWNLOADING)
		"ready":
			_set_state(State.READY_TO_INSTALL)
		"cancelled":
			_dropped = version
			_set_state(State.NONE)
		"failed":
			_dropped = version
			_set_state(State.FAILED)


func _set_state(next: State) -> void:
	state = next
	changed.emit()
