class_name SilkManager
extends Node3D
## Two-tap silk bridges: aim and tap an anchor, aim and tap again to string a
## line. Owns the spool budget, walkable lookup and save records.

signal silk_count_changed(remaining: int, max_lines: int)
signal spool_changed(amount: float, max_amount: float)
signal anchor_state_changed(pending: bool, anchor_pos: Vector3)
signal line_created(line: SilkLine)
signal line_removed(line: SilkLine)
signal anchor_feedback(message: String)

const ONE_TAP_FROM: float = 60.0
const MAX_LINES: int = GameConfig.MAX_SILK_LINES
const MIN_SPAN_LENGTH: float = GameConfig.MIN_SILK_SPAN
const MAX_SPAN_LENGTH: float = GameConfig.MAX_SILK_SPAN
const AIM_RAY_LENGTH: float = 165.0
const ANCHOR_NORMAL_OFFSET: float = 0.45
const RIBBON_HALF_WIDTH: float = 0.20
## The reticle sits above centre so the beetle never blocks the aim.
const AIM_SCREEN: Vector2 = Vector2(0.5, 0.36)
const SWAY_UPDATE_DISTANCE: float = 170.0

var spool: float = GameConfig.MAX_SPOOL
var max_spool: float = GameConfig.MAX_SPOOL

var _lines: Array[SilkLine] = []
var _pending: bool = false
var _pending_anchor: Vector3 = Vector3.ZERO
var _preview: SilkLine
var _marker: MeshInstance3D
var _reduced_motion: bool = false
var _time: float = 0.0
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()


## Set where there is only one line worth stringing.
var one_tap: bool = false


func _ready() -> void:
	_query.collision_mask = GameConfig.PROBE_MASK
	_query.hit_back_faces = false
	_preview = SilkLine.new()
	_preview.name = "Preview"
	_preview.visible = false
	_preview.material_override = _strand_material(30.0, true)
	add_child(_preview)
	var bead: SphereMesh = SphereMesh.new()
	bead.radius = 0.55
	bead.height = 1.1
	bead.radial_segments = 12
	bead.rings = 6
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("f4efff")
	_marker = MeshUtils.add_mesh_instance(self, bead, glow, "AnchorMarker")
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false


func _process(delta: float) -> void:
	_time = fposmod(_time + delta, 3600.0)
	var viewer: Camera3D = get_viewport().get_camera_3d()
	var motion: float = 0.25 if _reduced_motion else 1.0
	for line: SilkLine in _lines:
		if viewer != null and _distance_to_line(viewer.global_position, line) > SWAY_UPDATE_DISTANCE:
			continue
		var wind: Vector3 = WindSystem.sample_wind(line.point_at(0.5), true)
		line.update_curve(wind, _time, delta, motion)
		line.rebuild_ribbon(RIBBON_HALF_WIDTH)


func apply_settings(reduced_motion: bool) -> void:
	_reduced_motion = reduced_motion


func has_pending_anchor() -> bool:
	return _pending


func get_line_count() -> int:
	return _player_line_count()


func get_lines() -> Array[SilkLine]:
	return _lines


## Length the pending line would have with the current aim, or 0.
func get_preview_span() -> float:
	return _preview.span_length if _pending and _preview.visible else 0.0


static func span_cost(span: float) -> float:
	return GameConfig.SPOOL_BASE_COST + GameConfig.SPOOL_PER_MM * span


func set_spool(amount: float) -> void:
	spool = clampf(amount, 0.0, max_spool)
	spool_changed.emit(spool, max_spool)


func refill_spool(amount: float) -> void:
	set_spool(spool + amount)


## First tap anchors, second tap strings the line. Returns true when the tap
## did something. If the first aim finds nothing, the thread starts at the feet.
func try_anchor_action(cam: Camera3D, player_pos: Vector3) -> bool:
	var found: bool = _aim(cam)
	if one_tap and found and not _pending and _string_from_feet(player_pos):
		return true
	if not _pending:
		if _player_line_count() >= MAX_LINES:
			_deny("Every line is in use. Reel one back first.")
			return false
		if spool < span_cost(MIN_SPAN_LENGTH):
			_deny("The spool is nearly empty. Drink some dew.")
			return false
		if not found and not _probe_at(player_pos):
			_deny("Nothing to anchor to there.")
			return false
		_pending = true
		_pending_anchor = _hit.position + _hit.normal * ANCHOR_NORMAL_OFFSET
		_marker.position = _pending_anchor
		_marker.visible = true
		ProceduralAudio.play_sfx("silk_zip", 1.25, -12.0)
		anchor_state_changed.emit(true, _pending_anchor)
		return true
	if not found:
		_deny("Nothing to anchor to there.")
		return false
	var end: Vector3 = _hit.position + _hit.normal * ANCHOR_NORMAL_OFFSET
	var problem: String = _span_problem(_pending_anchor, end)
	if not problem.is_empty():
		_deny(problem)
		return false
	var start: Vector3 = _pending_anchor
	cancel_pending_anchor()
	set_spool(spool - span_cost(start.distance_to(end)))
	var line: SilkLine = create_line(start, end)
	pluck_line(line, 1.0)
	ProceduralAudio.play_sfx("silk_zip", 1.0, -7.0)
	return true


# One tap for the whole line, from the feet to where the camera aims. False when
# that cannot be done, and then two taps work as always.
func _string_from_feet(player_pos: Vector3) -> bool:
	var end: Vector3 = _hit.position + _hit.normal * ANCHOR_NORMAL_OFFSET
	if end.distance_to(player_pos) < ONE_TAP_FROM or _player_line_count() >= MAX_LINES or not _probe_at(player_pos):
		return false
	var start: Vector3 = _hit.position + _hit.normal * ANCHOR_NORMAL_OFFSET
	if not _span_problem(start, end).is_empty():
		return false
	set_spool(spool - span_cost(start.distance_to(end)))
	pluck_line(create_line(start, end), 1.0)
	ProceduralAudio.play_sfx("silk_zip", 1.0, -7.0)
	return true


## Redraws the ghost strand from the pending anchor to wherever the camera aims.
func update_preview(cam: Camera3D) -> void:
	if not _pending:
		return
	var found: bool = _aim(cam)
	_preview.visible = found
	if not found:
		return
	var end: Vector3 = _hit.position + _hit.normal * ANCHOR_NORMAL_OFFSET
	if end.distance_to(_pending_anchor) < 0.5:
		_preview.visible = false
		return
	_preview.configure(_pending_anchor, end)
	_preview.rebuild_ribbon(RIBBON_HALF_WIDTH * 0.8)
	var color: Color = Color("f0f2ff") if _span_problem(_pending_anchor, end).is_empty() else Color("e0533a")
	if _preview.material_override is ShaderMaterial:
		(_preview.material_override as ShaderMaterial).set_shader_parameter(&"base_color", color)


## Returns null when the span is outside the allowed range or no slot is free.
## Placement cost is charged by try_anchor_action, not here.
func create_line(a: Vector3, b: Vector3, custom_sag: float = -1.0, starter: bool = false) -> SilkLine:
	var span: float = a.distance_to(b)
	if span < MIN_SPAN_LENGTH or span > MAX_SPAN_LENGTH:
		return null
	if not starter and _player_line_count() >= MAX_LINES:
		return null
	var line: SilkLine = SilkLine.new()
	line.name = "Line"
	line.is_starter = starter
	line.configure(a, b, custom_sag)
	line.material_override = _strand_material(span, false)
	add_child(line, true)
	line.rebuild_ribbon(RIBBON_HALF_WIDTH)
	_lines.append(line)
	line_created.emit(line)
	_emit_count()
	return line


func cancel_pending_anchor() -> void:
	if not _pending:
		return
	_pending = false
	_marker.visible = false
	_preview.visible = false
	anchor_state_changed.emit(false, _pending_anchor)


## Takes back the newest player line and part of its thread.
func reel_last_line() -> bool:
	if _pending:
		cancel_pending_anchor()
		return true
	for i: int in range(_lines.size() - 1, -1, -1):
		var line: SilkLine = _lines[i]
		if line.is_starter:
			continue
		refill_spool(span_cost(line.span_length) * GameConfig.SPOOL_REFUND_RATIO)
		_remove_line(line)
		ProceduralAudio.play_sfx("silk_zip", 0.75, -9.0)
		return true
	_deny("No line of yours to reel in.")
	return false


func clear_all_lines() -> void:
	cancel_pending_anchor()
	while not _lines.is_empty():
		_remove_line(_lines[_lines.size() - 1])


func pluck_line(line: SilkLine, strength: float) -> void:
	if line == null or not is_instance_valid(line):
		return
	line.pluck(strength)
	ProceduralAudio.play_silk_pluck(line.span_length, clampf(strength * 0.6, 0.1, 1.0))


## Nearest strand within reach: {"line": SilkLine, "point": Vector3, "t": float}.
func find_walkable_line(world_pos: Vector3, max_radius: float = 4.2) -> Dictionary:
	var best: SilkLine = null
	var best_t: float = 0.0
	var best_d: float = max_radius * max_radius
	for line: SilkLine in _lines:
		if _distance_to_line(world_pos, line) > max_radius + line.sag + 3.0:
			continue
		var t: float = line.closest_t(world_pos)
		var d: float = line.point_at(t).distance_squared_to(world_pos)
		if d <= best_d:
			best_d = d
			best = line
			best_t = t
	if best == null:
		return {}
	return {"line": best, "point": best.point_at(best_t), "t": best_t}


func serialize_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: SilkLine in _lines:
		if line.is_starter:
			continue
		out.append({"a": _to_array(line.anchor_a), "b": _to_array(line.anchor_b), "sag": line.sag})
	return out


func restore_lines(records: Array) -> void:
	for record: Variant in records:
		if not record is Dictionary:
			continue
		var entry: Dictionary = record
		var a: Variant = _from_array(entry.get("a"))
		var b: Variant = _from_array(entry.get("b"))
		if a is Vector3 and b is Vector3:
			var sag: Variant = entry.get("sag", -1.0)
			create_line(a as Vector3, b as Vector3, float(sag) if sag is float or sag is int else -1.0)


func _remove_line(line: SilkLine) -> void:
	_lines.erase(line)
	line.visible = false
	line_removed.emit(line)
	line.queue_free()
	_emit_count()


func _player_line_count() -> int:
	var count: int = 0
	for line: SilkLine in _lines:
		if not line.is_starter:
			count += 1
	return count


func _emit_count() -> void:
	silk_count_changed.emit(MAX_LINES - _player_line_count(), MAX_LINES)


func _deny(message: String) -> void:
	ProceduralAudio.play_sfx("silk_deny", 1.0, -10.0)
	anchor_feedback.emit(message)


func _span_problem(a: Vector3, b: Vector3) -> String:
	var span: float = a.distance_to(b)
	if span < MIN_SPAN_LENGTH:
		return "Too close. A line needs %d mm." % int(MIN_SPAN_LENGTH)
	if span > MAX_SPAN_LENGTH:
		return "Too far. A line reaches %d mm." % int(MAX_SPAN_LENGTH)
	if spool < span_cost(span):
		return "Not enough thread on the spool."
	return ""


func _aim(cam: Camera3D) -> bool:
	if cam == null or not cam.is_inside_tree():
		return false
	var screen: Vector2 = cam.get_viewport().get_visible_rect().size * AIM_SCREEN
	var origin: Vector3 = cam.project_ray_origin(screen)
	return _cast(origin, origin + cam.project_ray_normal(screen) * AIM_RAY_LENGTH)


func _probe_at(pos: Vector3) -> bool:
	return _cast(pos + Vector3.UP * 0.8, pos + Vector3.DOWN * 3.0)


func _cast(from: Vector3, to: Vector3) -> bool:
	_query.from = from
	_query.to = to
	return get_world_3d().direct_space_state.intersect_ray_into(_query, _hit)


# Straight-chord distance, a cheap reject before walking the curve.
static func _distance_to_line(pos: Vector3, line: SilkLine) -> float:
	var ab: Vector3 = line.anchor_b - line.anchor_a
	var u: float = clampf((pos - line.anchor_a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return pos.distance_to(line.anchor_a + ab * u)


static func _strand_material(span: float, preview: bool) -> Material:
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.94, 0.95, 1.0, 0.6 if preview else 0.9)
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	fallback.roughness = 0.25
	fallback.emission_enabled = true
	fallback.emission = Color(0.35, 0.36, 0.42)
	var material: Material = MeshUtils.shader_material("res://shaders/silk_strand.gdshader", fallback)
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter(&"span_mm", span)
		(material as ShaderMaterial).set_shader_parameter(&"preview", 1.0 if preview else 0.0)
	return material


static func _to_array(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


static func _from_array(value: Variant) -> Variant:
	if not value is Array or (value as Array).size() != 3:
		return null
	for part: Variant in value as Array:
		if not (part is float or part is int) or not is_finite(float(part)):
			return null
	return Vector3(float(value[0]), float(value[1]), float(value[2]))
