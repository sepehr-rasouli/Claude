class_name WeatherAtmosphere
extends Node3D
## Blends light, sky, fog, wind and pooled airborne specks between four moods.

signal mood_changed(mood_id: int)

enum Mood { MORNING_DEW, GOLDEN_NOON, AMBER_DUSK, PASSING_MIST, FIREFLY_NIGHT }

## The order of a day: morning, noon, a shower, dusk, night.
const DAY_ORDER: Array[int] = [Mood.MORNING_DEW, Mood.GOLDEN_NOON, Mood.PASSING_MIST, Mood.AMBER_DUSK, Mood.FIREFLY_NIGHT]
const MOOD_NAMES: Array[String] = ["Morning dew", "Golden noon", "Amber dusk", "Passing shower", "Firefly night"]

const MAX_MOTES: int = 180
const MAX_DRIZZLE: int = 200
const BLEND_SECONDS: float = 9.0
const MOTE_BOX: Vector3 = Vector3(70.0, 34.0, 70.0)
const RAIN_BOX: Vector3 = Vector3(60.0, 44.0, 60.0)

const PRESETS: Dictionary = {
	Mood.MORNING_DEW: {"sun": Color(1.0, 0.90, 0.74), "sun_energy": 1.9, "ambient": Color(0.66, 0.76, 0.80), "ambient_energy": 0.62,
		"top": Color(0.42, 0.64, 0.80), "horizon": Color(0.98, 0.91, 0.74), "hedge": Color(0.45, 0.56, 0.34), "haze": 0.50,
		"fog": Color(0.90, 0.89, 0.76), "fog_density": 0.0013, "motes": 0.55, "rain": 0.0, "wind": 0.75, "wet": 0.25},
	Mood.GOLDEN_NOON: {"sun": Color(1.0, 0.95, 0.82), "sun_energy": 2.2, "ambient": Color(0.72, 0.78, 0.76), "ambient_energy": 0.66,
		"top": Color(0.32, 0.58, 0.82), "horizon": Color(0.94, 0.92, 0.80), "hedge": Color(0.38, 0.52, 0.26), "haze": 0.32,
		"fog": Color(0.86, 0.89, 0.80), "fog_density": 0.0008, "motes": 1.0, "rain": 0.0, "wind": 1.0, "wet": 0.0},
	Mood.AMBER_DUSK: {"sun": Color(1.0, 0.66, 0.36), "sun_energy": 1.9, "ambient": Color(0.62, 0.56, 0.66), "ambient_energy": 0.60,
		"top": Color(0.42, 0.44, 0.66), "horizon": Color(1.0, 0.72, 0.44), "hedge": Color(0.40, 0.34, 0.26), "haze": 0.45,
		"fog": Color(0.95, 0.72, 0.50), "fog_density": 0.0013, "motes": 0.8, "rain": 0.0, "wind": 0.6, "wet": 0.0},
	Mood.PASSING_MIST: {"sun": Color(0.84, 0.88, 0.90), "sun_energy": 0.70, "ambient": Color(0.70, 0.77, 0.80), "ambient_energy": 0.85,
		"top": Color(0.62, 0.70, 0.74), "horizon": Color(0.82, 0.86, 0.84), "hedge": Color(0.52, 0.60, 0.52), "haze": 0.75,
		"fog": Color(0.78, 0.83, 0.82), "fog_density": 0.0042, "motes": 0.1, "rain": 1.0, "wind": 1.35, "wet": 1.0},
	Mood.FIREFLY_NIGHT: {"sun": Color(0.56, 0.68, 1.0), "sun_energy": 0.85, "ambient": Color(0.34, 0.43, 0.66), "ambient_energy": 0.80,
		"top": Color(0.05, 0.08, 0.20), "horizon": Color(0.17, 0.24, 0.42), "hedge": Color(0.05, 0.09, 0.12), "haze": 0.25,
		"fog": Color(0.13, 0.20, 0.34), "fog_density": 0.0020, "motes": 0.35, "rain": 0.0, "wind": 0.45, "wet": 0.2},
}

var _sun: DirectionalLight3D
var _env: Environment
var _sky_material: ShaderMaterial
var _fill: DirectionalLight3D
var _target: Node3D
var _mood: int = Mood.MORNING_DEW
var _from: Dictionary = {}
var _now: Dictionary = {}
var _blend: float = 1.0
var _auto: bool = false
var _cycle_seconds: float = 80.0
var _mood_time: float = 0.0
var _reduced_motion: bool = false
var _mote_budget: int = 120
var _rain_budget: int = 130
var _time: float = 0.0
var _motes: MultiMeshInstance3D
var _rain: MultiMeshInstance3D
var _mote_material: ShaderMaterial
var _rain_material: ShaderMaterial
var _fallen: Vector3 = Vector3.ZERO


func setup(sun_light: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	_sun = sun_light
	_env = world_env.environment
	if _env.sky != null and _env.sky.sky_material is ShaderMaterial:
		_sky_material = _env.sky.sky_material as ShaderMaterial
	_fill = DirectionalLight3D.new()
	_fill.name = "BounceFillLight"
	_fill.rotation_degrees = Vector3(42.0, -142.0, 0.0)
	_fill.light_color = Color("b8c9a8")
	_fill.light_energy = 0.28
	_fill.shadow_enabled = false
	_fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_fill)
	_build_pools()
	set_mood(_mood, true)


func attach_target(target: Node3D) -> void:
	_target = target


func get_mood() -> int:
	return _mood


func set_mood(mood_id: int, instant: bool = false) -> void:
	_mood = clampi(mood_id, 0, Mood.size() - 1)
	_mood_time = 0.0
	if instant or _now.is_empty():
		_now = (PRESETS[_mood] as Dictionary).duplicate()
		_blend = 1.0
		_apply()
	else:
		_from = _now.duplicate()
		_blend = 0.0
	mood_changed.emit(_mood)


func advance_mood(instant: bool = false) -> void:
	set_mood(DAY_ORDER[(DAY_ORDER.find(_mood) + 1) % DAY_ORDER.size()], instant)


## 0 by day, 1 at night, blended through dusk.
func get_darkness() -> float:
	return clampf(1.0 - (float(_now.get("sun_energy", 1.5)) - 0.7) / 0.9, 0.0, 1.0) * (1.0 - get_rain_intensity())


func set_auto_cycle(enabled: bool, cycle_seconds: float = 80.0) -> void:
	_auto = enabled
	_cycle_seconds = maxf(cycle_seconds, BLEND_SECONDS + 1.0)
	_mood_time = 0.0


func apply_settings(quality: int, reduced_motion: bool) -> void:
	var params: Dictionary = GameConfig.get_quality_params(quality)
	_mote_budget = mini(int(params["motes"]), MAX_MOTES)
	_rain_budget = mini(int(params["drizzle"]), MAX_DRIZZLE)
	_reduced_motion = reduced_motion


func get_rain_intensity() -> float:
	return float(_now.get("rain", 0.0))


## Rain plus the morning dew left on the grass.
func get_ground_wetness() -> float:
	return float(_now.get("wet", 0.0))


func _process(delta: float) -> void:
	if _env == null:
		return
	_time = fposmod(_time + delta, 3600.0)
	_mood_time += delta
	if _auto and _mood_time > _cycle_seconds:
		advance_mood()
	if _blend < 1.0:
		_blend = minf(_blend + delta / BLEND_SECONDS, 1.0)
		var u: float = smoothstep(0.0, 1.0, _blend)
		var goal: Dictionary = PRESETS[_mood]
		for key: String in goal:
			_now[key] = lerp(_from[key], goal[key], u)
		_apply()
	_update_specks()


func _apply() -> void:
	_sun.light_color = _now["sun"]
	_sun.light_energy = _now["sun_energy"]
	_env.ambient_light_color = _now["ambient"]
	_env.ambient_light_energy = _now["ambient_energy"]
	_env.fog_light_color = _now["fog"]
	_env.fog_density = _now["fog_density"]
	WindSystem.global_strength = _now["wind"]
	if _sky_material != null:
		_sky_material.set_shader_parameter(&"top_color", _now["top"])
		_sky_material.set_shader_parameter(&"horizon_color", _now["horizon"])
		_sky_material.set_shader_parameter(&"hedge_color", _now["hedge"])
		_sky_material.set_shader_parameter(&"haze", _now["haze"])


# The specks move in their shader. Only their number and a few shared values
# change here.
func _update_specks() -> void:
	if _target == null:
		return
	var center: Vector3 = _target.global_position
	var motes: int = int(float(_mote_budget) * float(_now["motes"]) * (0.4 if _reduced_motion else 1.0))
	_show_specks(_motes, motes)
	_mote_material.set_shader_parameter(&"center", center)
	_mote_material.set_shader_parameter(&"clock", _time)
	_mote_material.set_shader_parameter(&"travel", Vector3(WindSystem.wind_dir.x, 0.0, WindSystem.wind_dir.y) * _time * 1.9)
	var drops: int = int(float(_rain_budget) * float(_now["rain"]))
	_show_specks(_rain, drops)
	if drops == 0:
		return
	var wind: Vector3 = WindSystem.sample_wind(center, true)
	var fall: Vector3 = Vector3(wind.x * 9.0, -62.0, wind.z * 9.0)
	# Keep the numbers small: whole boxes make no difference.
	_fallen = (_fallen + fall * get_process_delta_time()).posmodv(RAIN_BOX)
	_rain_material.set_shader_parameter(&"center", center)
	_rain_material.set_shader_parameter(&"travel", _fallen)
	_rain_material.set_shader_parameter(&"streak", -fall.normalized() * 2.3 / 0.11)


static func _show_specks(pool: MultiMeshInstance3D, count: int) -> void:
	pool.visible = count > 0
	if pool.multimesh.visible_instance_count != count:
		pool.multimesh.visible_instance_count = count


func _build_pools() -> void:
	_motes = _speck_pool("PollenMotes", MAX_MOTES, Color(1.0, 0.95, 0.72, 0.75), MOTE_BOX, 404)
	_rain = _speck_pool("Drizzle", MAX_DRIZZLE, Color(0.88, 0.94, 0.98, 0.42), RAIN_BOX, 405)
	_mote_material = _motes.material_override
	_rain_material = _rain.material_override
	_rain_material.set_shader_parameter(&"drift", 0.0)


func _speck_pool(node_name: String, count: int, color: Color, box: Vector3, seed_val: int) -> MultiMeshInstance3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = count
	multi.visible_instance_count = 0
	# Fixed bounds: the pool follows the player, so never let it be culled.
	multi.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	for i: int in count:
		multi.set_instance_custom_data(i, Color(rng.randf() * box.x, rng.randf() * box.y, rng.randf() * box.z, 0.11 if node_name == "Drizzle" else rng.randf_range(0.10, 0.24)))
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/specks.gdshader")
	material.set_shader_parameter(&"box", box)
	material.set_shader_parameter(&"tint", color)
	var pool: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pool.name = node_name
	pool.multimesh = multi
	pool.material_override = material
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	return pool
