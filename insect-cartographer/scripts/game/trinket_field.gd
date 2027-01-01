class_name TrinketField
extends Node3D
## Small treasures that wash up in the grass each dawn. People like them.

signal found(kind: String, at: Vector3)

const REACH: float = 4.6
const WAKE: float = 140.0

var _player: BugController
var _items: Array[Node3D] = []
var _kinds: Array[String] = []
var _time: float = 0.0
var _meshes: Dictionary[String, Array] = {}
# Items worth checking each step, sorted out again every 20 mm.
var _close: Array[int] = []
var _sorted_at: Vector3 = Vector3.INF


func setup(world: WorldRoot, clearings: Array[Vector3]) -> void:
	_player = world.player
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 505
	for i: int in FriendData.TRINKET_SPOTS:
		var inner: bool = i < FriendData.INNER_SPOTS
		var spot: Vector2 = PropsBuilder._free_spot(rng, 200.0 if inner else LandmarkData.WORLD_HALF - 40.0, clearings, 0.0 if inner else 215.0)
		var root: Node3D = Node3D.new()
		root.position = Vector3(spot.x, world.sample_height(spot.x, spot.y) + 1.5, spot.y)
		add_child(root)
		_items.append(root)
		_kinds.append("")
	wash_up(1)


## A new set of finds. The day decides what lies where.
func wash_up(day: int) -> void:
	for i: int in _items.size():
		var kind: String = FriendData.TRINKETS[int(MathNoise.hash01(i, day, 91) * float(FriendData.TRINKETS.size())) % FriendData.TRINKETS.size()]["id"]
		_items[i].visible = true
		if kind == _kinds[i]:
			continue
		_kinds[i] = kind
		for child: Node in _items[i].get_children():
			child.free()
		if not _meshes.has(kind):
			_meshes[kind] = _build_kind(kind)
		MeshUtils.add_mesh_instance(_items[i], _meshes[kind][0], CreatureMeshes.body_material(), "Body").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		MeshUtils.add_mesh_instance(_items[i], _meshes[kind][1], CreatureMeshes.glow_material(), "Glint")
		GameDirector._limit_sight(_items[i], 120.0)


# The find itself, and the glints around it.
static func _build_kind(kind: String) -> Array[ArrayMesh]:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	add_shape(soup, kind)
	var glint: MeshUtils.Soup = MeshUtils.Soup.new()
	for k: int in 3:
		var angle: float = TAU * float(k) / 3.0
		CreatureMeshes.ball(glint, Vector3(cos(angle) * 1.9, 0.9 + 0.5 * float(k), sin(angle) * 1.9), Vector3(0.13, 0.42, 0.13), Color.WHITE, 4, 2, FriendData.get_trinket(kind)["color"])
	return [soup.to_mesh(), glint.to_mesh()]


func get_spot(index: int) -> Vector3:
	return _items[index].position


func get_kind(index: int) -> String:
	return _kinds[index]


## Uncollected finds within `reach`.
func near(at: Vector3, reach: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for item: Node3D in _items:
		if item.visible and at.distance_to(item.position) < reach:
			out.append(item.position + Vector3.UP * 2.0)
	return out


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	var at: Vector3 = _player.global_position
	if at.distance_squared_to(_sorted_at) > 400.0:
		_sorted_at = at
		_close.clear()
		for i: int in _items.size():
			if at.distance_squared_to(_items[i].position) < WAKE * WAKE:
				_close.append(i)
	for i: int in _close:
		if not _items[i].visible:
			continue
		_items[i].rotation.y = _time * 1.5 + float(i)
		if at.distance_to(_items[i].position) < REACH:
			_items[i].visible = false
			found.emit(_kinds[i], _items[i].position)


static func add_shape(soup: MeshUtils.Soup, kind: String) -> void:
	var color: Color = FriendData.get_trinket(kind)["color"]
	match kind:
		"petal":
			MeshUtils.add_leaf(soup, Vector3(0.0, -0.7, 0.0), Vector3(0.0, 1.5, 0.5), Vector3.BACK, 0.95, 0.35, color.lightened(0.45), color, 7)
		"grain":
			CreatureMeshes.ball(soup, Vector3(0.0, 0.2, 0.0), Vector3(0.75, 0.95, 0.75), color, 5, 3, color.darkened(0.15))
		"pip":
			CreatureMeshes.ball(soup, Vector3.ZERO, Vector3(0.6, 1.0, 0.6), color, 10, 7)
			MeshUtils.add_leaf(soup, Vector3(0.0, 0.85, 0.0), Vector3(0.9, 1.5, 0.0), Vector3.UP, 0.35, 0.1, Color("5f8f3a"), Color("8fc05a"), 4)
		"thread":
			for k: int in 3:
				CreatureMeshes.ring(soup, Vector3(0.0, 0.2, 0.22 * float(k - 1)), 0.75 + 0.08 * float(k % 2), 0.13, color.lightened(0.12 * float(k)))
		"amber":
			CreatureMeshes.ball(soup, Vector3.ZERO, Vector3(0.95, 0.75, 0.7), color, 6, 4, Color("c8641a"))
			CreatureMeshes.ball(soup, Vector3(0.35, 0.25, -0.45), Vector3.ONE * 0.24, Color("ffe6a0"), 6, 4)
		"down":
			for k: int in 7:
				var angle: float = TAU * float(k) / 7.0
				MeshUtils.add_leaf(soup, Vector3(0.0, -0.5, 0.0), Vector3(cos(angle) * 0.95, 0.9, sin(angle) * 0.95), Vector3.UP, 0.32, 0.3, Color("d8d4c4"), color, 5)
