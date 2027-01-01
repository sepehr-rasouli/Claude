class_name SilkLine
extends MeshInstance3D
## One strung thread. Keeps a rest curve, a swaying curve, and a crossed
## two-plane ribbon rebuilt in place each frame without new arrays.

const SAMPLES: int = 21

var anchor_a: Vector3 = Vector3.ZERO
var anchor_b: Vector3 = Vector3.ZERO
var sag: float = 1.0
var span_length: float = 0.0
## Starter strands belong to the world: they are not reeled, charged or saved.
var is_starter: bool = false
var sample_points: PackedVector3Array = PackedVector3Array()

var _rest: PackedVector3Array = PackedVector3Array()
var _ribbon: ImmediateMesh = ImmediateMesh.new()
var _pluck_amp: float = 0.0
var _pluck_time: float = 0.0
var _side: Vector3 = Vector3.RIGHT


func _init() -> void:
	mesh = _ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sample_points.resize(SAMPLES)
	_rest.resize(SAMPLES)


static func default_sag(span: float) -> float:
	return clampf(span * 0.055, 0.3, 7.0)


func configure(a: Vector3, b: Vector3, custom_sag: float = -1.0) -> void:
	anchor_a = a
	anchor_b = b
	span_length = a.distance_to(b)
	sag = custom_sag if custom_sag >= 0.0 else default_sag(span_length)
	var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	_side = Vector3(-flat.z, 0.0, flat.x).normalized() if flat.length_squared() > 0.01 else Vector3.RIGHT
	for i: int in SAMPLES:
		var t: float = float(i) / float(SAMPLES - 1)
		_rest[i] = a.lerp(b, t) + Vector3.DOWN * (4.0 * sag * t * (1.0 - t))
		sample_points[i] = _rest[i]


func pluck(strength: float) -> void:
	_pluck_amp = minf(_pluck_amp + strength, 1.6)
	_pluck_time = 0.0


func point_at(t: float) -> Vector3:
	var f: float = clampf(t, 0.0, 1.0) * float(SAMPLES - 1)
	var i: int = mini(int(f), SAMPLES - 2)
	return sample_points[i].lerp(sample_points[i + 1], f - float(i))


func tangent_at(t: float) -> Vector3:
	var i: int = clampi(int(clampf(t, 0.0, 1.0) * float(SAMPLES - 1)), 0, SAMPLES - 2)
	return (sample_points[i + 1] - sample_points[i]).normalized()


## Closest curve parameter to `pos`.
func closest_t(pos: Vector3) -> float:
	var best_t: float = 0.0
	var best_d: float = INF
	for i: int in SAMPLES - 1:
		var a: Vector3 = sample_points[i]
		var ab: Vector3 = sample_points[i + 1] - a
		var u: float = clampf((pos - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d: float = pos.distance_squared_to(a + ab * u)
		if d < best_d:
			best_d = d
			best_t = (float(i) + u) / float(SAMPLES - 1)
	return best_t


## Sways the curve with one wind sample taken at mid-span, plus any pluck.
func update_curve(wind: Vector3, time: float, delta: float, motion_scale: float) -> void:
	_pluck_time += delta
	_pluck_amp *= exp(-2.6 * delta)
	var sway: Vector3 = wind * clampf(span_length * 0.012, 0.1, 1.3) * motion_scale
	var ring: float = _pluck_amp * sin(_pluck_time * 34.0 / sqrt(maxf(span_length, 14.0) / 20.0)) * motion_scale
	for i: int in SAMPLES:
		var t: float = float(i) / float(SAMPLES - 1)
		var belly: float = 4.0 * t * (1.0 - t)
		var ripple: float = 0.12 * sin(time * 3.1 + t * 9.0) * motion_scale
		sample_points[i] = _rest[i] + sway * belly + (Vector3.UP * ring + _side * (ring * 0.4 + ripple)) * belly


func rebuild_ribbon(half_width: float) -> void:
	_ribbon.clear_surfaces()
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_plane(_side * half_width, Vector3.UP)
	_emit_plane(Vector3.UP * half_width, _side)
	_ribbon.surface_end()


func _emit_plane(offset: Vector3, normal: Vector3) -> void:
	for i: int in SAMPLES - 1:
		var u0: float = float(i) / float(SAMPLES - 1)
		var u1: float = float(i + 1) / float(SAMPLES - 1)
		var a: Vector3 = sample_points[i]
		var b: Vector3 = sample_points[i + 1]
		_vertex(a - offset, Vector2(u0, 0.0), normal)
		_vertex(b - offset, Vector2(u1, 0.0), normal)
		_vertex(b + offset, Vector2(u1, 1.0), normal)
		_vertex(a - offset, Vector2(u0, 0.0), normal)
		_vertex(b + offset, Vector2(u1, 1.0), normal)
		_vertex(a + offset, Vector2(u0, 1.0), normal)


func _vertex(pos: Vector3, uv: Vector2, normal: Vector3) -> void:
	_ribbon.surface_set_normal(normal)
	_ribbon.surface_set_uv(uv)
	_ribbon.surface_add_vertex(pos)
