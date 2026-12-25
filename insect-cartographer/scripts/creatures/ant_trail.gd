class_name AntTrail
extends MultiMeshInstance3D
## Ants marching between the hill and the strawberries, drawn as one MultiMesh.
## They cost nothing while the beetle is far away.

const ANTS: int = 30
const SPEED: float = 9.0
const WAKE: float = 120.0
const STOPS: Array[Vector2] = [
	Vector2(-128.0, 156.0), Vector2(-108.0, 164.0), Vector2(-88.0, 160.0), Vector2(-66.0, 172.0), Vector2(-44.0, 168.0), Vector2(-24.0, 178.0), Vector2(-4.0, 186.0),
]

var _player: BugController
var _path: Curve3D = Curve3D.new()
var _along: float = 0.0


func setup(height_fn: Callable, player: BugController) -> void:
	name = "AntTrail"
	_player = player
	for i: int in STOPS.size() - 1:
		for step: int in 6:
			var spot: Vector2 = STOPS[i].lerp(STOPS[i + 1], float(step) / 6.0)
			_path.add_point(Vector3(spot.x, float(height_fn.call(spot.x, spot.y)), spot.y))
	var holder: Node3D = Node3D.new()
	CreatureMeshes.build("ant", holder)
	var body: Mesh = (holder.get_child(0) as MeshInstance3D).mesh
	holder.free()
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = body
	multi.instance_count = ANTS
	multi.custom_aabb = AABB(Vector3(-150.0, -20.0, 140.0), Vector3(160.0, 60.0, 60.0))
	multimesh = multi
	material_override = CreatureMeshes.body_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_march(0.0)


func _physics_process(delta: float) -> void:
	var at: Vector3 = _player.global_position
	visible = at.z > 60.0 and at.x < 110.0 and not _player.area_bounds.has_volume()
	if visible and Vector2(at.x + 66.0, at.z - 168.0).length() < WAKE:
		_march(delta)


# Even ants walk out, odd ants walk home on the other side of the road.
func _march(delta: float) -> void:
	var length: float = _path.get_baked_length()
	_along = fposmod(_along + SPEED * delta, length)
	for i: int in ANTS:
		var out: bool = i % 2 == 0
		var at: float = fposmod(_along + length * float(i) / float(ANTS), length)
		if not out:
			at = length - at
		var here: Vector3 = _path.sample_baked(at)
		var ahead: Vector3 = _path.sample_baked(minf(at + 1.5, length)) - _path.sample_baked(maxf(at - 1.5, 0.0))
		var facing: Vector3 = MathNoise.tangent(ahead if out else -ahead, Vector3.UP, Vector3.FORWARD)
		var side: Vector3 = facing.cross(Vector3.UP)
		var bob: float = 0.12 * sin(_along * 2.4 + float(i))
		multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(facing, Vector3.UP).scaled(Vector3.ONE * 0.8), here + side * 1.7 + Vector3.UP * (bob - 0.35)))
