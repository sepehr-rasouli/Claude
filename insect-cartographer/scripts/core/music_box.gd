class_name MusicBox
extends Node
## Plays quiet, never-repeating music from three baked notes. Each hour of the
## day has its own scale, pace and colour.

const VOICES: int = 12
const ROOT_HZ: float = 220.0

# scale: semitones above the root. beat: seconds. density: chance of a note.
const TUNES: Array[Dictionary] = [
	{"scale": [0, 2, 4, 7, 9, 12, 14, 16], "beat": 0.42, "density": 0.55, "voice": "mus_harp", "chords": [0, 5, 9, 7]},
	{"scale": [0, 2, 4, 6, 7, 9, 11, 12, 14], "beat": 0.36, "density": 0.60, "voice": "mus_harp", "chords": [0, 2, 7, 4]},
	{"scale": [0, 3, 5, 7, 10, 12, 15], "beat": 0.50, "density": 0.50, "voice": "mus_bell", "chords": [0, 8, 3, 10]},
	{"scale": [0, 2, 3, 7, 9, 12, 14], "beat": 0.46, "density": 0.45, "voice": "mus_harp", "chords": [0, 5, 3, 7]},
	{"scale": [0, 2, 5, 7, 9, 12, 14, 17], "beat": 0.62, "density": 0.42, "voice": "mus_bell", "chords": [0, 9, 5, 2]},
]

var mood: int = 0
var buffers: Dictionary = {}
## 0 is a walk in the grass. Gliding and rolling add a running figure on top, and
## `dance` adds a beat.
var energy: float = 0.0
var dance: bool = false

var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _clock: float = 1.5
var _half: float = 0.0
var _run: int = 0
var _lively: float = 0.0
var _step: int = 0
var _degree: int = 3
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = &"Music"
		add_child(voice)
		_voices.append(voice)


func stop() -> void:
	buffers = {}
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.stream = null


func _process(delta: float) -> void:
	if buffers.is_empty():
		return
	var tune: Dictionary = TUNES[clampi(mood, 0, TUNES.size() - 1)]
	_lively = move_toward(_lively, 1.0 if dance else energy, delta * 1.2)
	_tick_run(tune, delta)
	_clock -= delta
	if _clock > 0.0:
		return
	_clock += float(tune["beat"])
	if _clock < 0.0:
		_clock = float(tune["beat"])
	# Phrases of 32 steps, then a rest, so silence is part of the piece.
	var phrase: int = _step / 32
	var beat: int = _step % 32
	_step = (_step + 1) % 3200
	if phrase % 4 == 3 and _lively < 0.3:
		return
	var chord: int = (tune["chords"] as Array)[(beat / 8) % 4]
	if beat % 8 == 0:
		_play("mus_pad", chord - 12, -17.0)
		_play("mus_pad", chord - 5, -20.0)
	var strong: bool = beat % 4 == 0
	if _rng.randf() > float(tune["density"]) + (0.25 if strong else 0.0):
		return
	var scale: Array = tune["scale"]
	_degree = clampi(_degree + _rng.randi_range(-2, 2), 0, scale.size() - 1)
	_play(tune["voice"], int(scale[_degree]) + 12, (-15.0 if strong else -19.0) + _rng.randf_range(-2.0, 1.0))


# Quick broken chords while the beetle flies or rolls, and a drum for dancing.
func _tick_run(tune: Dictionary, delta: float) -> void:
	if _lively < 0.15:
		_half = 0.0
		return
	_half -= delta
	if _half > 0.0:
		return
	_half += float(tune["beat"]) * 0.5
	var chord: int = (tune["chords"] as Array)[((_step % 32) / 8) % 4]
	_run = (_run + 1) % 16
	if dance:
		if _run % 4 == 0:
			_play("mus_drum", -12, -9.0)
		elif _run % 4 == 2:
			_play("mus_drum", 7, -15.0)
	if _run % 2 == 0 or _lively > 0.6:
		_play("mus_harp", chord + [0, 7, 12, 16, 19, 16, 12, 7][_run % 8] + (12 if _lively > 0.8 else 0), lerpf(-27.0, -18.0, _lively))


func _play(id: String, semitone: int, volume: float) -> void:
	var stream: AudioStreamWAV = buffers.get(id) as AudioStreamWAV
	if stream == null:
		return
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = stream
	voice.pitch_scale = clampf(pow(2.0, float(semitone) / 12.0), 0.25, 4.0)
	voice.volume_db = volume
	voice.play()
