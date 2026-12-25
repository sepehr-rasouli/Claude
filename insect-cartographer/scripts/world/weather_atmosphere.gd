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
		"fog": Color(0.90, 0.89, 0.76), "fog_density": 0.0020, "motes": 0.55, "rain": 0.0, "wind": 0.75, "wet": 0.25},
	Mood.GOLDEN_NOON: {"sun": Color(1.0, 0.95, 0.82), "sun_energy": 2.2, "ambient": Color(0.72, 0.78, 0.76), "ambient_energy": 0.66,
		"top": Color(0.32, 0.58, 0.82), "horizon": Color(0.94, 0.92, 0.80), "hedge": Color(0.38, 0.52, 0.26), "haze": 0.32,
		"fog": Color(0.86, 0.89, 0.80), "fog_density": 0.0012, "motes": 1.0, "rain": 0.0, "wind": 1.0, "wet": 0.0},
	Mood.AMBER_DUSK: {"sun": Color(1.0, 0.66, 0.36), "sun_energy": 1.9, "ambient": Color(0.62, 0.56, 0.66), "ambient_energy": 0.60,
		"top": Color(0.42, 0.44, 0.66), "horizon": Color(1.0, 0.72, 0.44), "hedge": Color(0.40, 0.34, 0.26), "haze": 0.45,
		"fog": Color(0.95, 0.72, 0.50), "fog_density": 0.0020, "motes": 0.8, "rain": 0.0, "wind": 0.6, "wet": 0.0},
	Mood.PASSING_MIST: {"sun": Color(0.84, 0.88, 0.90), "sun_energy": 0.70, "ambient": Color(0.70, 0.77, 0.80), "ambient_energy": 0.85,
		"top": Color(0.62, 0.70, 0.74), "horizon": Color(0.82, 0.86, 0.84), "hedge": Color(0.52, 0.60, 0.52), "haze": 0.75,
		"fog": Color(0.78, 0.83, 0.82), "fog_density": 0.0060, "motes": 0.1, "rain": 1.0, "wind": 1.35, "wet": 1.0},
	Mood.FIREFLY_NIGHT: {"sun": Color(0.56, 0.68, 1.0), "sun_energy": 0.85, "ambient": Color(0.34, 0.43, 0.66), "ambient_energy": 0.80,
		"top": Color(0.05, 0.08, 0.20), "horizon": Color(0.17, 0.24, 0.42), "hedge": Color(0.05, 0.09, 0.12), "haze": 0.25,
		"fog": Color(0.13, 0.20, 0.34), "fog_density": 0.0030, "motes": 0.35, "rain": 0.0, "wind": 0.45, "wet": 0.2},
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
var _mote_seeds: PackedVector3Array = PackedVector3Array()
var _rain_seeds: PackedVector3Array = PackedVector3Array()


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


# Specks wrap inside a box centred on the target, so a small pool always
# surrounds the player.
func _update_specks() -> void:
	var viewer: Camera3D = get_viewport().get_camera_3d()
	if _target == null or viewer == null:
		return
	var center: Vector3 = _target.global_position
	var wind: Vector3 = WindSystem.sample_wind(center, true)
	var motes: int = int(float(_mote_budget) * float(_now["motes"]) * (0.4 if _reduced_motion else 1.0))
	_motes.multimesh.visible_instance_count = motes
	var facing: Basis = viewer.global_transform.basis
	for i: int in motes:
		var home: Vector3 = _mote_seeds[i]
		var drift: Vector3 = Vector3(_time * 1.9 * WindSystem.wind_dir.x + sin(_time * 0.5 + home.y) * 2.0, sin(_time * 0.37 + home.x) * 1.6, _time * 1.9 * WindSystem.wind_dir.y + cos(_time * 0.43 + home.z) * 2.0)
		var size: float = 0.10 + 0.14 * MathNoise.hash01(i, 0, 71)
		_motes.multimesh.set_instance_transform(i, Transform3D(facing.scaled(Vector3.ONE * size), _wrap(home + drift, center, MOTE_BOX)))
	var drops: int = int(float(_rain_budget) * float(_now["rain"]))
	_rain.multimesh.visible_instance_count = drops
	if drops == 0:
		return
	var fall: Vector3 = Vector3(wind.x * 9.0, -62.0, wind.z * 9.0)
	var streak: Vector3 = -fall.normalized()
	var side: Vector3 = streak.cross(facing.z).normalized()
	var streak_basis: Basis = Basis(side * 0.055, streak * 2.3, side.cross(streak))
	for i: int in drops:
		_rain.multimesh.set_instance_transform(i, Transform3D(streak_basis, _wrap(_rain_seeds[i] + fall * _time, center, RAIN_BOX)))


static func _wrap(pos: Vector3, center: Vector3, box: Vector3) -> Vector3:
	return center + (pos - center + box * 0.5).posmodv(box) - box * 0.5


func _build_pools() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	for i: int in MAX_MOTES:
		_mote_seeds.append(Vector3(rng.randf(), rng.randf(), rng.randf()) * MOTE_BOX)
	for i: int in MAX_DRIZZLE:
		_rain_seeds.append(Vector3(rng.randf(), rng.randf(), rng.randf()) * RAIN_BOX)
	_motes = _speck_pool("PollenMotes", MAX_MOTES, Color(1.0, 0.95, 0.72, 0.75))
	_rain = _speck_pool("Drizzle", MAX_DRIZZLE, Color(0.88, 0.94, 0.98, 0.42))


func _speck_pool(node_name: String, count: int, color: Color) -> MultiMeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = count
	multi.visible_instance_count = 0
	# Fixed bounds: the pool follows the player, so never let it be culled.
	multi.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	material.albedo_texture = _soft_dot()
	material.disable_receive_shadows = true
	var pool: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pool.name = node_name
	pool.multimesh = multi
	pool.material_override = material
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	return pool


static func _soft_dot() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture
