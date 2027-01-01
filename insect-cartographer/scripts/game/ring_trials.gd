class_name RingTrials
extends Node3D
## Three timed ring courses. Passing the tall gold ring starts the clock.

signal started(course: String)
signal ring_passed(index: int, total: int)
signal finished(id: String, seconds: float, medal: int)
signal missed(course: String)

const RING_RADIUS: float = 4.2
const REACH: float = 5.0

## Seconds since the start ring, or -1 when no course is running.
var clock: float = -1.0
var enabled: bool = true

var _player: BugController
var _course: int = -1
var _next: int = 0
var _points: Array[PackedVector3Array] = []
var _gates: Array[Node3D] = []
var _rings: Array[MeshInstance3D] = []
var _time: float = 0.0
var _cooldown: float = 0.0


func setup(world: WorldRoot) -> void:
	_player = world.player
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = RING_RADIUS - 0.35
	torus.outer_radius = RING_RADIUS
	torus.rings = 28
	torus.ring_segments = 6
	for course: Dictionary in LawnLayout.TRIALS:
		var points: PackedVector3Array = PackedVector3Array()
		for point: Vector3 in course["rings"]:
			points.append(Vector3(point.x, world.sample_height(point.x, point.z) + point.y, point.z))
		_points.append(points)
		var gate: Node3D = Node3D.new()
		gate.name = "Gate_" + str(course["id"])
		add_child(gate)
		gate.position = points[0]
		_orient(gate, points[1] - points[0])
		var hoop: MeshInstance3D = MeshUtils.add_mesh_instance(gate, torus, _material(Color("ffcf4a")), "Hoop")
		hoop.rotation.x = PI * 0.5
		var label: Label3D = Label3D.new()
		label.text = course["name"]
		label.font = UiKit.serif()
		label.font_size = 96
		label.outline_size = 24
		label.pixel_size = 0.015
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.outline_modulate = UiKit.INK
		label.position.y = RING_RADIUS + 1.6
		gate.add_child(label)
		_gates.append(gate)
	for i: int in 2:
		var ring: MeshInstance3D = MeshUtils.add_mesh_instance(self, torus, _material(Color("7ff0c0") if i == 0 else Color(0.5, 0.94, 0.75, 0.3)), "Ring%d" % i)
		ring.visible = false
		_rings.append(ring)


func is_running() -> bool:
	return _course >= 0


func get_course_name() -> String:
	return LawnLayout.TRIALS[_course]["name"] if _course >= 0 else ""


func get_next_point() -> Vector3:
	return _points[_course][_next] if _course >= 0 else Vector3.INF


func get_progress() -> String:
	return "%d of %d" % [_next, _points[_course].size()] if _course >= 0 else ""


func get_points(index: int) -> PackedVector3Array:
	return _points[index]


## 3 gold, 2 silver, 1 bronze.
static func medal_for(index: int, seconds: float) -> int:
	var course: Dictionary = LawnLayout.TRIALS[index]
	if seconds <= float(course["gold"]):
		return 3
	return 2 if seconds <= float(course["silver"]) else 1


func cancel() -> void:
	if _course < 0:
		return
	_gates[_course].visible = true
	_course = -1
	clock = -1.0
	_cooldown = 3.0
	for ring: MeshInstance3D in _rings:
		ring.visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	var at: Vector3 = _player.global_position
	if _course < 0:
		for i: int in _gates.size():
			(_gates[i].get_child(0) as Node3D).scale = Vector3.ONE * (1.0 + 0.04 * sin(_time * 3.0))
			if enabled and _cooldown <= 0.0 and at.distance_to(_points[i][0]) < REACH - 0.6:
				_begin(i)
				return
		return
	clock += delta
	if at.distance_to(_points[_course][_next]) < REACH:
		_next += 1
		ring_passed.emit(_next, _points[_course].size())
		if _next >= _points[_course].size():
			var done: int = _course
			var seconds: float = clock
			cancel()
			finished.emit(str(LawnLayout.TRIALS[done]["id"]), seconds, medal_for(done, seconds))
			return
		_show_next()
	elif clock > float(LawnLayout.TRIALS[_course]["limit"]):
		var course_name: String = get_course_name()
		cancel()
		missed.emit(course_name)


func _begin(index: int) -> void:
	_course = index
	_next = 1
	clock = 0.0
	_gates[index].visible = false
	_show_next()
	started.emit(get_course_name())


func _show_next() -> void:
	for i: int in 2:
		var slot: int = _next + i
		_rings[i].visible = slot < _points[_course].size()
		if _rings[i].visible:
			_rings[i].position = _points[_course][slot]
			_orient(_rings[i], _points[_course][slot] - _points[_course][slot - 1])
			_rings[i].rotate_object_local(Vector3.RIGHT, PI * 0.5)


static func _orient(node: Node3D, along: Vector3) -> void:
	node.basis = Basis.looking_at(MathNoise.tangent(along, Vector3.UP, Vector3.FORWARD), Vector3.UP)


static func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
