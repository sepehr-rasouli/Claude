extends Node
## Deterministic meadow wind (autoload `WindSystem`). The same formula is
## mirrored in grass_blade.gdshader so silk, beetle and grass lean together.

var wind_time: float = 0.0
var wind_dir: Vector2 = Vector2(0.86, 0.51)
var global_strength: float = 1.0
var intensity_mult: float = 1.0
var current_occlusion: float = 0.0
var current_muffle: float = 0.0

var _player_pos: Vector3 = Vector3(0.0, -1000.0, 0.0)


func _ready() -> void:
	# Menus pause the game, not the breeze behind them.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	# Wrapped at a common period of every sine below, so the loop is seamless
	# and float precision stays safe on mobile GPUs during long sessions.
	wind_time = fposmod(wind_time + delta, TAU * 100.0)
	RenderingServer.global_shader_parameter_set(&"ic_wind_time", wind_time)
	RenderingServer.global_shader_parameter_set(&"ic_wind_dir", wind_dir)
	RenderingServer.global_shader_parameter_set(&"ic_wind_strength", global_strength * intensity_mult)
	RenderingServer.global_shader_parameter_set(&"ic_player_pos", _player_pos)
	var lens: Camera3D = get_viewport().get_camera_3d()
	if lens != null:
		RenderingServer.global_shader_parameter_set(&"ic_camera_pos", lens.global_position)


func sample_wind(pos: Vector3, ignore_occ: bool = false) -> Vector3:
	var wind: Vector3 = sample_wind_raw(pos, wind_time, wind_dir, global_strength * intensity_mult)
	if ignore_occ:
		return wind
	return wind * (1.0 - current_occlusion)


static func sample_wind_raw(pos: Vector3, t: float, dir: Vector2, strength: float) -> Vector3:
	var d: Vector2 = dir.normalized() if dir.length_squared() > 0.000001 else Vector2.RIGHT
	var phase: float = pos.x * d.x + pos.z * d.y
	var gust: float = 0.55 + 0.30 * sin(t * 1.10 - phase * 0.045) + 0.15 * sin(t * 2.70 - phase * 0.110 + 1.7)
	var cross_gust: float = 0.18 * sin(t * 1.90 + pos.x * 0.07 - pos.z * 0.05)
	return Vector3(
		(d.x * gust - d.y * cross_gust) * strength,
		0.06 * sin(t * 2.30 + phase * 0.08) * strength,
		(d.y * gust + d.x * cross_gust) * strength
	)


## 0 near the lawn floor, 1 high on a stem, reduced by whatever shelters the player.
func get_exposed_factor(pos: Vector3) -> float:
	return clampf(0.25 + pos.y / 48.0, 0.0, 1.0) * (1.0 - current_occlusion)


func set_occlusion(occ: float, muf: float) -> void:
	current_occlusion = clampf(occ, 0.0, 1.0)
	current_muffle = clampf(muf, 0.0, 1.0)


func update_player_pos(pos: Vector3) -> void:
	_player_pos = pos
