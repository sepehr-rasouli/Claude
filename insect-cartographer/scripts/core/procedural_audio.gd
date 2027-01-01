extends Node
## Every sound is synthesised at boot, so the game ships no audio files
## (autoload `ProceduralAudio`). Baking runs on a worker thread; calls made
## before it finishes are silently skipped.

const RATE: int = 22050
const LOOP_SPARE_FRAMES: int = 4
const POOL_SIZE: int = 10
const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const BUS_MUSIC: StringName = &"Music"

var buffers: Dictionary = {}
var voices: VoiceBox

var _pool: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _wind_player: AudioStreamPlayer
var _pen_player: AudioStreamPlayer
var _cricket_player: AudioStreamPlayer
var _music: MusicBox
var _night: bool = false
var _bake_task: int = -1
var _baked: Dictionary = {}
var _pen_active: bool = false
var _wind_level: float = 0.0
var _wind_target: float = 0.0
var _last_step: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(BUS_AMBIENCE)
	_ensure_bus(BUS_SFX)
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(VoiceBox.BUS)
	for i: int in POOL_SIZE:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = BUS_SFX
		add_child(voice)
		_pool.append(voice)
	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = BUS_AMBIENCE
	_wind_player.volume_db = -60.0
	add_child(_wind_player)
	_pen_player = AudioStreamPlayer.new()
	_pen_player.bus = BUS_SFX
	_pen_player.volume_db = -14.0
	add_child(_pen_player)
	_cricket_player = AudioStreamPlayer.new()
	_cricket_player.bus = BUS_AMBIENCE
	_cricket_player.volume_db = -60.0
	add_child(_cricket_player)
	_music = MusicBox.new()
	_music.name = "MusicBox"
	add_child(_music)
	voices = VoiceBox.new()
	voices.name = "Voices"
	add_child(voices)
	_bake_task = WorkerThreadPool.add_task(_bake_on_worker, false, "Bake procedural audio")


func _exit_tree() -> void:
	if _bake_task != -1:
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
	for voice: AudioStreamPlayer in _pool:
		voice.stop()
		voice.stream = null
	_wind_player.stop()
	_wind_player.stream = null
	_pen_player.stop()
	_pen_player.stream = null
	_cricket_player.stop()
	_cricket_player.stream = null
	_music.stop()


func _process(delta: float) -> void:
	if _bake_task != -1 and WorkerThreadPool.is_task_completed(_bake_task):
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
		buffers = _baked
		_wind_player.stream = buffers["wind_bed"]
		_wind_player.play()
		_pen_player.stream = buffers["pen_scratch"]
		_cricket_player.stream = buffers["crickets"]
		_cricket_player.play()
		_music.buffers = buffers
	_wind_level = lerpf(_wind_level, _wind_target, 1.0 - exp(-2.5 * delta))
	_wind_player.volume_db = linear_to_db(maxf(_wind_level, 0.001))
	_cricket_player.volume_db = move_toward(_cricket_player.volume_db, -16.0 if _night else -60.0, delta * 12.0)


func play_footstep(surf: int, impact: float = 1.0) -> void:
	var key: String = "step_soft"
	match surf:
		GameConfig.SurfaceType.DRY_WOOD, GameConfig.SurfaceType.TERRACOTTA:
			key = "step_hard"
		GameConfig.SurfaceType.RUSTED_IRON, GameConfig.SurfaceType.PAINTED_ENAMEL:
			key = "step_metal"
		GameConfig.SurfaceType.SILK_LINE:
			key = "step_silk"
	_last_step = (_last_step + 1) % 5
	play_sfx(key, 0.92 + 0.04 * float(_last_step), linear_to_db(clampf(impact, 0.05, 1.5)) - 13.0)


func play_sfx(id: String, pitch: float = 1.0, vol_off: float = 0.0) -> void:
	var stream: AudioStreamWAV = buffers.get(id) as AudioStreamWAV
	if stream == null:
		return
	var voice: AudioStreamPlayer = _pool[_next_voice]
	_next_voice = (_next_voice + 1) % POOL_SIZE
	voice.stream = stream
	voice.pitch_scale = clampf(pitch, 0.25, 4.0)
	voice.volume_db = vol_off
	voice.play()


## Longer strands ring lower, like a slack string.
func play_silk_pluck(span: float, intensity: float = 0.8) -> void:
	var pitch: float = clampf(sqrt(40.0 / maxf(span, 4.0)), 0.5, 2.0)
	play_sfx("silk_pluck", pitch, linear_to_db(clampf(intensity, 0.05, 1.0)) - 5.0)


func set_pen_scratch_active(active: bool) -> void:
	if active == _pen_active:
		return
	_pen_active = active
	if active and _pen_player.stream != null:
		_pen_player.play()
	else:
		_pen_player.stop()


func update_wind_bed(exposed: float, muffle: float) -> void:
	_wind_target = clampf(0.10 + exposed * 0.45, 0.0, 1.0) * (1.0 - 0.75 * clampf(muffle, 0.0, 1.0))


func set_music_mood(mood: int) -> void:
	_music.mood = mood
	_night = mood == 4


## How lively the music is: 0 on foot, up to 1 in full flight.
func set_music_energy(energy: float) -> void:
	_music.energy = energy


func set_dance(on: bool) -> void:
	_music.dance = on


func apply_volumes(m: float, a: float, s: float, music: float = 0.6, voice: float = 0.8) -> void:
	_set_bus_level(&"Master", m)
	_set_bus_level(BUS_AMBIENCE, a)
	_set_bus_level(BUS_SFX, s)
	_set_bus_level(BUS_MUSIC, music)
	_set_bus_level(VoiceBox.BUS, voice)


func _bake_on_worker() -> void:
	_baked = bake_all_buffers()


static func bake_all_buffers() -> Dictionary:
	return {
		"step_soft": _wav(_noise_hit(0.07, 70.0, 0.14, 0.5, 11)),
		"step_hard": _wav(_mix(_noise_hit(0.05, 120.0, 0.55, 0.45, 12), _tone(0.05, 620.0, 480.0, 90.0, 0.35))),
		"step_metal": _wav(_mix(_noise_hit(0.05, 130.0, 0.7, 0.25, 13), _bell(0.16, 1450.0, 32.0, 0.35))),
		"step_silk": _wav(_tone(0.09, 880.0, 760.0, 45.0, 0.4)),
		"jump": _wav(_mix(_tone(0.16, 260.0, 540.0, 18.0, 0.4), _noise_hit(0.10, 38.0, 0.3, 0.3, 14))),
		"land": _wav(_mix(_noise_hit(0.16, 30.0, 0.12, 0.8, 15), _tone(0.12, 150.0, 80.0, 28.0, 0.5))),
		"wing_open": _wav(_noise_hit(0.22, 14.0, 0.35, 0.5, 16)),
		"dew_splash": _wav(_mix(_tone(0.34, 1250.0, 420.0, 13.0, 0.4), _noise_hit(0.26, 17.0, 0.5, 0.4, 17))),
		"landmark_chime": _wav(_mix(_mix(_bell(1.5, 523.25, 2.8, 0.34), _delay(_bell(1.35, 659.25, 3.0, 0.32), 0.12)), _delay(_bell(1.25, 783.99, 3.0, 0.32), 0.24))),
		"curio_chime": _wav(_mix(_bell(1.0, 880.0, 4.0, 0.35), _delay(_bell(0.9, 1318.5, 4.5, 0.30), 0.09))),
		"silk_zip": _wav(_mix(_tone(0.26, 380.0, 1500.0, 9.0, 0.3), _noise_hit(0.24, 12.0, 0.75, 0.3, 18))),
		"silk_pluck": _wav(_pluck(1.0, 294.0, 0.8, 19)),
		"silk_deny": _wav(_tone(0.16, 210.0, 150.0, 16.0, 0.45)),
		"grass_flick": _wav(_noise_hit(0.13, 26.0, 0.6, 0.45, 20)),
		"map_open": _wav(_noise_hit(0.30, 11.0, 0.28, 0.6, 21)),
		"ui_tick": _wav(_tone(0.04, 940.0, 880.0, 90.0, 0.35)),
		"coin": _wav(_mix(_bell(0.35, 1175.0, 9.0, 0.32), _delay(_bell(0.3, 1568.0, 10.0, 0.26), 0.05))),
		"heal": _wav(_mix(_bell(0.8, 587.33, 5.0, 0.30), _delay(_bell(0.7, 880.0, 5.0, 0.28), 0.10))),
		"hurt": _wav(_mix(_tone(0.30, 330.0, 120.0, 9.0, 0.6), _noise_hit(0.22, 16.0, 0.35, 0.5, 22))),
		"thud": _wav(_mix(_tone(0.22, 120.0, 55.0, 14.0, 0.7), _noise_hit(0.16, 24.0, 0.15, 0.6, 23))),
		"bounce": _wav(_mix(_tone(0.34, 170.0, 620.0, 9.0, 0.5), _tone(0.30, 340.0, 930.0, 12.0, 0.2))),
		"hiss": _wav(_noise_hit(0.55, 6.0, 0.85, 0.32, 24)),
		"gust": _wav(_gust(3.0)),
		"chirp": _wav(_mix(_tone(0.11, 2600.0, 3400.0, 14.0, 0.35), _mix(_delay(_tone(0.11, 3300.0, 2500.0, 14.0, 0.35), 0.15), _delay(_tone(0.20, 2700.0, 3700.0, 9.0, 0.35), 0.31)))),
		"talk": _wav(_mix(_tone(0.09, 420.0, 520.0, 20.0, 0.35), _mix(_delay(_tone(0.09, 560.0, 470.0, 20.0, 0.35), 0.10), _delay(_tone(0.13, 480.0, 640.0, 16.0, 0.35), 0.21)))),
		"quest": _wav(_mix(_mix(_bell(0.9, 440.0, 4.5, 0.28), _delay(_bell(0.8, 554.37, 4.5, 0.26), 0.10)), _delay(_bell(0.9, 659.25, 4.0, 0.28), 0.20))),
		"mus_drum": _wav(_mix(_tone(0.22, 190.0, 90.0, 18.0, 0.7), _noise_hit(0.05, 90.0, 0.2, 0.25, 26))),
		"mus_harp": _wav(_pluck(1.8, MusicBox.ROOT_HZ, 0.7, 25)),
		"mus_bell": _wav(_bell(2.2, MusicBox.ROOT_HZ, 2.2, 0.42)),
		"mus_pad": _wav(_pad(4.4, MusicBox.ROOT_HZ, 0.42)),
		"crickets": _wav(_cricket_loop(2.0), true),
		"pen_scratch": _wav(_pen_loop(1.0), true),
		"wind_bed": _wav(_wind_loop(4.0), true),
	}


func _set_bus_level(bus_name: StringName, level: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, level <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(clampf(level, 0.001, 1.0)))


static func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, &"Master")


## Godot 4.8 reads one frame past `loop_end` before it wraps (godot#124849). On
## Android that lands on a guard page and kills the app, so loops carry spare
## frames copied from their start, which also keeps the seam silent.
static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var spare: int = LOOP_SPARE_FRAMES if loop else 0
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize((samples.size() + spare) * 2)
	for i: int in samples.size() + spare:
		bytes.encode_s16(i * 2, int(clampf(samples[i % samples.size()], -1.0, 1.0) * 32000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


static func _buffer(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * float(RATE)))
	return out


## Sine sweep with exponential decay.
static func _tone(seconds: float, from_hz: float, to_hz: float, decay: float, gain: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(seconds)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		phase += TAU * lerpf(from_hz, to_hz, t / seconds) / float(RATE)
		out[i] = sin(phase) * exp(-decay * t) * minf(t * 400.0, 1.0) * gain
	return out


static func _bell(seconds: float, hz: float, decay: float, gain: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(seconds)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		var w: float = TAU * hz * t
		var body: float = sin(w) + 0.45 * sin(w * 2.76) * exp(-decay * t) + 0.22 * sin(w * 5.40) * exp(-3.0 * decay * t)
		out[i] = body * exp(-decay * t) * minf(t * 300.0, 1.0) * gain * 0.7
	return out


## Low-passed noise burst. `brightness` is the one-pole coefficient, 0 to 1.
static func _noise_hit(seconds: float, decay: float, brightness: float, gain: float, seed_val: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var out: PackedFloat32Array = _buffer(seconds)
	var low: float = 0.0
	var makeup: float = gain / sqrt(brightness)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		low += (rng.randf_range(-1.0, 1.0) - low) * brightness
		out[i] = low * exp(-decay * t) * minf(t * 500.0, 1.0) * makeup
	return out


## Karplus-Strong string.
static func _pluck(seconds: float, hz: float, gain: float, seed_val: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var period: int = int(float(RATE) / hz)
	var line: PackedFloat32Array = PackedFloat32Array()
	line.resize(period)
	for i: int in period:
		line[i] = rng.randf_range(-1.0, 1.0)
	var out: PackedFloat32Array = _buffer(seconds)
	for i: int in out.size():
		var at: int = i % period
		out[i] = line[at] * gain * (1.0 - float(i) / float(out.size()))
		line[at] = (line[at] + line[(at + 1) % period]) * 0.498
	return out


static func _pen_loop(seconds: float) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	var out: PackedFloat32Array = _buffer(seconds)
	var low: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / float(out.size())
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.6
		out[i] = low * maxf(0.0, sin(TAU * t * 5.0)) * 0.5
	return out


## Slow swell of three detuned partials, for chords under the melody.
static func _pad(seconds: float, hz: float, gain: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(seconds)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		var u: float = t / seconds
		var w: float = TAU * hz * t
		var body: float = sin(w) + 0.5 * sin(w * 1.004 + 0.6) + 0.18 * sin(w * 2.0) + 0.06 * sin(w * 3.0)
		out[i] = body * sin(PI * pow(u, 0.6)) * gain * 0.55
	return out


## One breath of wind, rising and falling.
static func _gust(seconds: float) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 33
	var out: PackedFloat32Array = _buffer(seconds)
	var low: float = 0.0
	for i: int in out.size():
		var u: float = float(i) / float(out.size())
		var swell: float = pow(sin(PI * u), 2.0)
		low += (rng.randf_range(-1.0, 1.0) - low) * (0.04 + 0.16 * swell)
		out[i] = low * swell * 2.2
	return out


## Two crickets answering each other. Whole cycles, so the loop is seamless.
static func _cricket_loop(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(seconds)
	for i: int in out.size():
		var u: float = float(i) / float(out.size())
		var t: float = float(i) / float(RATE)
		var near: float = pow(maxf(sin(TAU * u * 2.0), 0.0), 0.5) * maxf(sin(TAU * u * 60.0), 0.0)
		var far: float = pow(maxf(-sin(TAU * u * 2.0), 0.0), 0.7) * maxf(sin(TAU * u * 46.0), 0.0) * 0.45
		out[i] = (near * sin(TAU * 4200.0 * t) + far * sin(TAU * 3700.0 * t)) * 0.35
	return out


## The tail is cross-faded into the head so the loop has no seam.
static func _wind_loop(seconds: float) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 32
	var count: int = int(seconds * float(RATE))
	var fade: int = RATE / 2
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(count + fade)
	var a: float = 0.0
	var b: float = 0.0
	for i: int in raw.size():
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.045
		b += (a - b) * 0.09
		var t: float = float(i) / float(count)
		raw[i] = b * 7.0 * (0.75 + 0.25 * sin(TAU * t))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in count:
		out[i] = raw[i]
		if i < fade:
			out[i] = lerpf(raw[count + i], raw[i], float(i) / float(fade))
	return out


static func _delay(samples: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(seconds)
	out.append_array(samples)
	return out


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var longer: PackedFloat32Array = a if a.size() >= b.size() else b
	var shorter: PackedFloat32Array = b if a.size() >= b.size() else a
	var out: PackedFloat32Array = longer.duplicate()
	for i: int in shorter.size():
		out[i] += shorter[i]
	return out
