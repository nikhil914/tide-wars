extends Node
## Short synthesised sounds and haptic patterns. Both respect the saved settings.
## Every sound is generated here at start-up; the game ships no audio files.

const MIX_RATE: int = 22050
const VOLUME_DB: float = -10.0
const PLAYERS: int = 8
## name: [start Hz, end Hz, seconds, noise 0..1, second partial ratio (0 for none)]
const TONES: Dictionary = {
	"tap": [720.0, 640.0, 0.05, 0.0, 0.0],
	"select": [560.0, 760.0, 0.07, 0.0, 1.5],
	"step": [300.0, 240.0, 0.06, 0.35, 0.0],
	"shove": [150.0, 70.0, 0.16, 0.45, 0.0],
	"bonk": [200.0, 170.0, 0.12, 0.1, 0.0],
	"undo": [700.0, 420.0, 0.14, 0.0, 1.5],
	"splash": [900.0, 300.0, 0.42, 0.85, 0.0],
	"tide": [180.0, 260.0, 0.75, 0.9, 0.0],
	"good": [520.0, 880.0, 0.14, 0.0, 2.0],
	"bad": [240.0, 150.0, 0.22, 0.15, 0.0],
	"star1": [660.0, 660.0, 0.2, 0.0, 2.0],
	"star2": [784.0, 784.0, 0.2, 0.0, 2.0],
	"star3": [988.0, 988.0, 0.28, 0.0, 2.0],
	"win": [523.0, 1046.0, 0.5, 0.0, 1.5],
	"lose": [330.0, 165.0, 0.55, 0.1, 0.0],
	"sheet": [400.0, 520.0, 0.08, 0.2, 0.0],
	"scuff": [260.0, 200.0, 0.06, 0.8, 0.0],
	"pop": [380.0, 820.0, 0.1, 0.05, 0.0],
	"gull": [1250.0, 950.0, 0.22, 0.2, 1.5],
	"pull": [180.0, 320.0, 0.2, 0.55, 0.0],
	"pile": [140.0, 90.0, 0.18, 0.75, 0.0],
	"burst": [300.0, 1200.0, 0.22, 0.4, 0.0],
	"leap": [340.0, 900.0, 0.16, 0.1, 1.5],
	"slam": [110.0, 55.0, 0.26, 0.6, 0.0],
}
const TICK_MS: int = 12
const HAPTIC_MS: int = 25

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	for key: String in TONES:
		var t: Array = TONES[key]
		_streams[key] = _make_tone(float(t[0]), float(t[1]), float(t[2]), float(t[3]), float(t[4]))
	for i: int in PLAYERS:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = VOLUME_DB
		add_child(p)
		_players.append(p)


func has(name: String) -> bool:
	return _streams.has(name)


func play(name: String, pitch: float = 1.0) -> void:
	if not Save.sound_on() or not _streams.has(name):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.play()


func buzz(ms: int = HAPTIC_MS) -> void:
	if Save.haptics_on():
		Input.vibrate_handheld(ms)


## Light tick for a tap, select or step.
func tick() -> void:
	buzz(TICK_MS)


## Two quick ticks for a move that is not allowed.
func reject() -> void:
	_pattern([TICK_MS, 70, TICK_MS])


## Rising three-pulse pattern for a win.
func success() -> void:
	_pattern([20, 90, 30, 90, 50])


## Plays a list of [on, off, on, ...] milliseconds.
func _pattern(steps: Array) -> void:
	if not Save.haptics_on() or not is_inside_tree():
		return
	var wait: float = 0.0
	for i: int in steps.size():
		var ms: int = int(steps[i])
		if i % 2 == 0:
			if wait <= 0.0:
				Input.vibrate_handheld(ms)
			else:
				get_tree().create_timer(wait).timeout.connect(Input.vibrate_handheld.bind(ms))
		wait += ms / 1000.0


func _make_tone(from_hz: float, to_hz: float, seconds: float, noise: float, partial: float) -> AudioStreamWAV:
	var count: int = int(MIX_RATE * seconds)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	var phase2: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var k: float = float(i) / float(count)
		var hz: float = lerpf(from_hz, to_hz, k)
		phase += TAU * hz / MIX_RATE
		phase2 += TAU * hz * partial / MIX_RATE
		var env: float = minf(1.0, k * 40.0) * pow(1.0 - k, 1.6)
		var tone: float = sin(phase) * 0.7 + signf(sin(phase)) * 0.08
		if partial > 0.0:
			tone += sin(phase2) * 0.25
		# One-pole low-pass keeps the noise soft, like surf rather than hiss.
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * clampf(hz / 4000.0, 0.03, 0.6)
		var s: float = (tone * (1.0 - noise) + lp * noise * 2.2) * env
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = bytes
	return wav
