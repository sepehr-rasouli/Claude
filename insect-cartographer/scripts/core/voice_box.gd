class_name VoiceBox
extends Node
## Speaks gibberish. Each voice is ten short syllables, five vowels with a soft
## or a hard start, sung by a small vocal tract and baked on a worker thread the
## first time someone comes near.

const BUS: StringName = &"Voices"
const RATE: int = 22050
const PLAYERS: int = 5
# The three resonances of a mouth saying a, e, i, o, u.
const MOUTHS: Array[Vector3] = [Vector3(800.0, 1250.0, 2600.0), Vector3(500.0, 1850.0, 2600.0), Vector3(310.0, 2250.0, 3000.0), Vector3(500.0, 880.0, 2500.0), Vector3(340.0, 780.0, 2300.0)]

var spoken: int = 0

var _baked: Dictionary[String, Array] = {}
var _tasks: Dictionary[String, int] = {}
var _wet: Dictionary[String, Array] = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
# Syllables of short exclamations still to be said.
var _queue: Array[Dictionary] = []
var _clock: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in PLAYERS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = BUS
		add_child(player)
		_players.append(player)


func _exit_tree() -> void:
	for id: String in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[id])
	_tasks.clear()
	for player: AudioStreamPlayer in _players:
		player.stop()
		player.stream = null


## Starts baking a voice, so it is there when needed.
func prepare(id: String) -> void:
	if id.is_empty() or _baked.has(id) or _tasks.has(id):
		return
	var out: Array[AudioStreamWAV] = []
	_wet[id] = out
	_tasks[id] = WorkerThreadPool.add_task(_bake_into.bind(VoiceData.get_voice(id), out), false, "Bake a voice")


func is_ready(id: String) -> bool:
	return _baked.has(id)


## Gets a voice ready to speak and drops what was still to be said. With `wait`
## it is ready at once; without, the first syllables may go unheard.
func begin(id: String, wait: bool = true) -> void:
	prepare(id)
	if wait and _tasks.has(id):
		_collect(id)
	_queue.clear()


## Says one syllable from VoiceData.read().
func say(id: String, step: Dictionary, volume: float = 0.0) -> void:
	if not _baked.has(id):
		return
	spoken += 1
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % PLAYERS
	player.stream = _baked[id][int(step["vowel"]) * 2 + int(step["hard"])]
	player.pitch_scale = clampf(pow(2.0, float(step["tune"]) / 12.0), 0.4, 2.6)
	player.volume_db = volume + linear_to_db(maxf(float(step["gain"]), 0.05))
	player.play()


## A short exclamation without words. `mood` above 0 rises, below 0 falls.
func babble(id: String, count: int, mood: float, volume: float = 0.0) -> void:
	prepare(id)
	var voice: Dictionary = VoiceData.get_voice(id)
	var gap: float = maxf(float(voice["long"]) * 0.82, 0.075)
	var from: float = _clock
	for i: int in count:
		var u: float = float(i) / maxf(float(count - 1), 1.0)
		_queue.append({"id": id, "when": from + gap * float(i) * randf_range(0.9, 1.15), "until": from + 1.5, "vowel": randi() % 5, "hard": randf() < 0.4,
			"tune": mood * u + randf_range(-0.5, 0.5) * float(voice["lilt"]), "gain": 1.0, "volume": volume})


func hush() -> void:
	_queue.clear()
	for player: AudioStreamPlayer in _players:
		player.stop()


func _process(delta: float) -> void:
	_clock += delta
	for id: String in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[id]):
			_collect(id)
	for i: int in range(_queue.size() - 1, -1, -1):
		var step: Dictionary = _queue[i]
		if _clock < float(step["when"]):
			continue
		# Not baked yet: wait a moment, then let it go.
		if _baked.has(step["id"]):
			say(step["id"], step, step["volume"])
		elif _clock < float(step["until"]):
			continue
		_queue.remove_at(i)


func _collect(id: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_tasks[id])
	_tasks.erase(id)
	_baked[id] = _wet[id]
	_wet.erase(id)


static func _bake_into(voice: Dictionary, out: Array[AudioStreamWAV]) -> void:
	for vowel: int in MOUTHS.size():
		for hard: bool in [false, true]:
			out.append(_stream(syllable(voice, vowel, hard)))


## One syllable: a buzz from the throat, some breath, and three resonances.
static func syllable(voice: Dictionary, vowel: int, hard: bool) -> PackedFloat32Array:
	var long: float = voice["long"]
	var count: int = int((long + 0.035) * float(RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7 + vowel
	var hz: float = voice["hz"]
	var head: float = voice["head"]
	var wave: String = voice["wave"]
	var breath: float = voice["breath"]
	var trill: float = voice["trill"]
	var depth: float = voice["depth"]
	var slide: float = voice["slide"]
	var mouth: Vector3 = MOUTHS[vowel] * head
	var step: float = 1.0 / float(RATE)
	# Two-pole resonators: a1, a2, gain and two samples of memory each.
	var a1: Vector3 = Vector3.ZERO
	var a2: Vector3 = Vector3.ZERO
	var level: Vector3 = Vector3.ZERO
	for k: int in 3:
		var centre: float = minf(mouth[k], float(RATE) * 0.45)
		var r: float = exp(-PI * [110.0, 140.0, 220.0][k] * head * step)
		a1[k] = 2.0 * r * cos(TAU * centre * step)
		a2[k] = -r * r
		level[k] = (1.0 - r) * [1.0, 0.75, 0.4][k]
	var y1: Vector3 = Vector3.ZERO
	var y2: Vector3 = Vector3.ZERO
	var phase: float = 0.0
	var peak: float = 0.001
	var attack: float = 0.005 if hard else 0.018
	for i: int in count:
		var t: float = float(i) * step
		var u: float = t / long
		phase = fposmod(phase + hz * pow(2.0, slide * (u - 0.3) / 12.0) * step, 1.0)
		var source: float = 0.0
		match wave:
			"buzz":
				source = (0.9 if phase < 0.22 else -0.25) + 0.3 * sin(TAU * phase)
			"flute":
				source = 0.9 * sin(TAU * phase) + 0.22 * sin(TAU * phase * 2.0)
			"glass":
				source = 0.8 * sin(TAU * phase) + 0.30 * sin(TAU * phase * 3.0) * exp(-14.0 * t)
			_:
				source = 1.0 - 2.0 * phase + 0.4 * sin(TAU * phase)
		var air: float = rng.randf_range(-1.0, 1.0)
		source = source * (1.0 - breath * 0.7) + air * breath * 0.9
		if hard and t < 0.012:
			source += air * 1.6 * (1.0 - t / 0.012)
		var y: Vector3 = level * source + a1 * y1 + a2 * y2
		y2 = y1
		y1 = y
		# Pure tones pass the mouth by, or they would vanish between resonances.
		var dry: float = 0.35 if wave == "flute" or wave == "glass" else 0.06
		var sound: float = y.x + y.y + y.z + source * dry * 0.5
		var shape: float = minf(t / attack, 1.0) * (1.0 - smoothstep(0.55, 1.0, t / (long + 0.03)))
		if depth > 0.0:
			shape *= 1.0 - depth * (0.5 - 0.5 * cos(TAU * trill * t))
		out[i] = sound * shape
		peak = maxf(peak, absf(out[i]))
	var gain: float = 0.62 * float(voice["gain"]) / peak
	for i: int in count:
		out[i] *= gain
	return out


static func _stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
