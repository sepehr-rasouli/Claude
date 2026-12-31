class_name Sparkles
extends MultiMeshInstance3D
## Bursts of paper confetti and glitter. One pool, one draw call, and no cost
## while nothing flies.

const MOST: int = 180
const GRAVITY: float = 46.0

var flying: int = 0

var _at: PackedVector3Array = PackedVector3Array()
var _speed: PackedVector3Array = PackedVector3Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _time: float = 0.0


func _ready() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.55, 0.8)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = MOST
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	# The pieces move, so the box is set by hand around the last burst.
	custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	_at.resize(MOST)
	_speed.resize(MOST)
	_left.resize(MOST)
	_size.resize(MOST)
	visible = false


func burst(at: Vector3, colors: Array[Color], count: int, speed: float = 22.0) -> void:
	if flying == 0:
		global_position = at
		for i: int in MOST:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
	for i: int in count:
		var k: int = _next
		_next = (_next + 1) % MOST
		var angle: float = randf() * TAU
		var up: float = randf_range(0.35, 1.0)
		_at[k] = at - global_position
		_speed[k] = Vector3(cos(angle) * (1.0 - up * 0.6), up, sin(angle) * (1.0 - up * 0.6)) * speed * randf_range(0.6, 1.2)
		_left[k] = randf_range(0.7, 1.4)
		_size[k] = randf_range(0.7, 1.3)
		multimesh.set_instance_color(k, colors[i % colors.size()])
	flying = 1
	visible = true


func _process(delta: float) -> void:
	if flying == 0:
		return
	_time += delta
	flying = 0
	for i: int in MOST:
		if _left[i] <= 0.0:
			continue
		_left[i] -= delta
		_speed[i] += Vector3.DOWN * GRAVITY * delta
		# Paper soon falls slowly.
		_speed[i] *= 1.0 - 2.4 * delta
		_at[i] += _speed[i] * delta
		var size: float = _size[i] * clampf(_left[i] * 3.0, 0.0001, 1.0)
		var turn: float = _time * (5.0 + float(i % 5)) + float(i)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(turn, turn * 0.7, turn * 0.4)).scaled(Vector3.ONE * size), _at[i]))
		flying += 1
	visible = flying > 0
