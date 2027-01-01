class_name LightMirrors
extends Node3D
## Dew mirrors at three watch places. A bead of crystal throws a beam, each
## mirror sends the light it gets where it faces, and a brass bell waits at the
## end. Tapping the pen beside a mirror turns it by an eighth.

signal turned(at: Vector3)
signal lit(site: int, at: Vector3)

const REACH: float = 6.0
const BEAM_LENGTH: float = 46.0
const LIFT: float = 5.0
const HIT: float = 1.4
const WAKE: float = 150.0

var _player: BugController
var _sites: Array[Node3D] = []
var _heads: Array[Array] = []
var _turns: Array[Array] = []
var _beams: Array[Array] = []
var _done: Array[bool] = []
var _pillars: Array[MeshInstance3D] = []
var _bells: Array[Node3D] = []
var _bell_swing: float = 0.0
var _wait: float = 0.0


func setup(world: WorldRoot, flags: Array) -> void:
	_player = world.player
	for i: int in ChapterData.SITES.size():
		_build_site(world, i)
		_done.append(flags.has("mirror_%d" % i))
		if _done[i]:
			_pillars[i].visible = true
		_trace(i)


func is_lit(site: int) -> bool:
	return _done[site]


func get_mirror(site: int, index: int) -> Vector3:
	return (_heads[site][index] as Node3D).global_position


func get_turn(site: int, index: int) -> int:
	return _turns[site][index]


## The nearest watch place that is still dark, or INF.
func nearest(at: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for i: int in _sites.size():
		if not _done[i] and at.distance_squared_to(_sites[i].position) < at.distance_squared_to(best):
			best = _sites[i].position
	return best


## The mirror a tap would turn: x is the place, y the mirror. (-1, -1) if none.
func mirror_here(at: Vector3) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = REACH
	for i: int in _sites.size():
		if at.distance_squared_to(_sites[i].position) > 3600.0:
			continue
		for k: int in _heads[i].size():
			var head: Vector3 = (_heads[i][k] as Node3D).global_position
			var gap: float = Vector2(at.x - head.x, at.z - head.z).length()
			if gap < best_d:
				best_d = gap
				best = Vector2i(i, k)
	return best


func turn(which: Vector2i) -> void:
	_turns[which.x][which.y] = (int(_turns[which.x][which.y]) + 1) % 8
	turned.emit(get_mirror(which.x, which.y))
	_trace(which.x)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		for site: Node3D in _sites:
			site.visible = _player.global_position.distance_to(site.position) < WAKE + 60.0
	_bell_swing = maxf(_bell_swing - delta, 0.0)
	for i: int in _sites.size():
		if not _sites[i].visible:
			continue
		for k: int in _heads[i].size():
			var head: Node3D = _heads[i][k]
			head.rotation.y = lerp_angle(head.rotation.y, _yaw(_turns[i][k]), MathNoise.damp(12.0, delta))
		_bells[i].rotation.x = 0.5 * _bell_swing * sin(_bell_swing * 9.0)


# Eighths clockwise from east, seen from above.
static func _dir(eighth: int) -> Vector2:
	return Vector2.from_angle(float(eighth) * TAU / 8.0)


# Heads are modelled facing -Z.
static func _yaw(eighth: int) -> float:
	var out: Vector2 = _dir(eighth)
	return atan2(-out.x, -out.y)


# Follows the light from the crystal and lays a beam along every stretch.
func _trace(site: int) -> void:
	var data: Dictionary = ChapterData.SITES[site]
	var mirrors: Array = data["mirrors"]
	var at: Vector2 = data["source"]
	var dir: Vector2 = Vector2.RIGHT
	var used: Array[int] = []
	var arrived: bool = false
	for leg: int in _beams[site].size():
		var beam: MeshInstance3D = _beams[site][leg]
		beam.visible = not arrived and used.size() == leg
		if not beam.visible:
			continue
		var length: float = BEAM_LENGTH
		var next: int = -1
		for stone: Vector2 in data["stones"]:
			length = minf(length, _along(at, dir, stone, 3.0))
		for k: int in mirrors.size():
			var d: float = _along(at, dir, mirrors[k], HIT)
			if d < length:
				length = d
				next = k
		if _along(at, dir, data["bell"], HIT) < length:
			length = _along(at, dir, data["bell"], HIT)
			arrived = true
			next = -1
		var middle: Vector2 = at + dir * length * 0.5
		beam.transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)).scaled_local(Vector3(1.0, 1.0, length)), Vector3(middle.x, LIFT, middle.y))
		if next >= 0 and not used.has(next):
			used.append(next)
			at = mirrors[next]
			dir = _dir(_turns[site][next])
	if arrived and not _done[site]:
		_done[site] = true
		_pillars[site].visible = true
		_bell_swing = 2.5
		lit.emit(site, _sites[site].position + Vector3((data["bell"] as Vector2).x, LIFT, (data["bell"] as Vector2).y))


# Distance along a beam to something in its way, or INF.
static func _along(from: Vector2, dir: Vector2, mark: Vector2, wide: float) -> float:
	var gap: Vector2 = mark - from
	var ahead: float = gap.dot(dir)
	return ahead if ahead > 1.0 and absf(gap.cross(dir)) < wide else INF


func _build_site(world: WorldRoot, index: int) -> void:
	var data: Dictionary = ChapterData.SITES[index]
	var at: Vector2 = data["pos"]
	var spots: Array[Vector2] = [data["source"], data["bell"]]
	spots.append_array(data["mirrors"] as Array)
	# Everything stands at one height, on stalks as long as the ground asks.
	var top: float = -INF
	for spot: Vector2 in spots:
		top = maxf(top, world.sample_height(at.x + spot.x, at.y + spot.y))
	var site: Node3D = Node3D.new()
	site.name = "Watch%d" % index
	site.position = Vector3(at.x, top, at.y)
	add_child(site)
	_sites.append(site)
	var still: MeshUtils.Soup = MeshUtils.Soup.new()
	for spot: Vector2 in spots:
		var foot: float = world.sample_height(at.x + spot.x, at.y + spot.y) - top - 0.6
		MeshUtils.add_tube(still, PackedVector3Array([Vector3(spot.x, foot, spot.y), Vector3(spot.x, foot + 1.0, spot.y), Vector3(spot.x, LIFT - 1.6, spot.y)]), PackedFloat32Array([1.5, 0.55, 0.4]), 8, Color("6a4a2c"), Color("b98a4c"))
	for stone: Vector2 in data["stones"]:
		MeshUtils.add_rock(still, Vector3(stone.x, world.sample_height(at.x + stone.x, at.y + stone.y) - top + 2.6, stone.y), Vector3(3.2, 6.4, 3.0), 40 + index * 7 + int(stone.x), Color("8d8a80"))
	MeshUtils.add_solid(site, still.to_mesh(), CreatureMeshes.body_material(), "Stalks", GameConfig.SurfaceType.DRY_WOOD)
	var source: Vector2 = data["source"]
	var gem: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(gem, Vector3(source.x, LIFT, source.y), Vector3(1.5, 1.9, 1.5), Color("fff6c8"), 6, 4, Color("ffc850"))
	MeshUtils.add_mesh_instance(site, gem.to_mesh(), CreatureMeshes.glow_material(), "Crystal")
	var heads: Array[Node3D] = []
	for spot: Vector2 in data["mirrors"]:
		var head: Node3D = Node3D.new()
		head.position = Vector3(spot.x, LIFT, spot.y)
		site.add_child(head)
		var frame: MeshUtils.Soup = MeshUtils.Soup.new()
		CreatureMeshes.ring(frame, Vector3.ZERO, 1.9, 0.28, Color("d9a441"))
		# A little arrow on top says which way the light will go.
		MeshUtils.add_leaf(frame, Vector3(0.0, 2.4, 0.8), Vector3(0.0, 2.4, -2.4), Vector3.UP, 0.8, 0.0, Color("c8502e"), Color("ff8a4a"), 4)
		MeshUtils.add_mesh_instance(head, frame.to_mesh(), CreatureMeshes.body_material(), "Frame")
		var glass: MeshUtils.Soup = MeshUtils.Soup.new()
		CreatureMeshes.ball(glass, Vector3.ZERO, Vector3(1.75, 1.75, 0.22), Color("c8eef8"), 16, 8, Color("7fc4dc"))
		MeshUtils.add_mesh_instance(head, glass.to_mesh(), CreatureMeshes.glow_material(), "Glass")
		heads.append(head)
	_heads.append(heads)
	_turns.append((data["turns"] as Array).duplicate())
	for k: int in heads.size():
		heads[k].rotation.y = _yaw(_turns[index][k])
	var bell_at: Vector2 = data["bell"]
	var bell: Node3D = Node3D.new()
	bell.position = Vector3(bell_at.x, LIFT + 2.2, bell_at.y)
	site.add_child(bell)
	var brass: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(brass, PackedVector2Array([Vector2(0.0, -3.4), Vector2(2.1, -3.6), Vector2(1.5, -2.2), Vector2(1.2, -0.8), Vector2(0.3, 0.0), Vector2(0.0, 0.1)]), 16, Color("a86a22"), Color("ffd870"))
	MeshUtils.add_mesh_instance(bell, brass.to_mesh(), CreatureMeshes.body_material(), "Bell")
	_bells.append(bell)
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.albedo_color = Color(1.0, 0.82, 0.38, 0.75)
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.5, 0.5, 1.0)
	var beams: Array[MeshInstance3D] = []
	for k: int in heads.size() + 1:
		var beam: MeshInstance3D = MeshUtils.add_mesh_instance(site, box, light, "Beam%d" % k)
		beam.visible = false
		beams.append(beam)
	_beams.append(beams)
	var column: CylinderMesh = CylinderMesh.new()
	column.top_radius = 3.2
	column.bottom_radius = 1.0
	column.height = 220.0
	column.radial_segments = 10
	column.rings = 1
	column.cap_top = false
	column.cap_bottom = false
	var glow: StandardMaterial3D = light.duplicate() as StandardMaterial3D
	glow.albedo_color = Color(1.0, 0.84, 0.45, 0.22)
	var pillar: MeshInstance3D = MeshUtils.add_mesh_instance(site, column, glow, "Pillar", Transform3D(Basis.IDENTITY, Vector3(bell_at.x, LIFT + 110.0, bell_at.y)))
	pillar.visible = false
	_pillars.append(pillar)
