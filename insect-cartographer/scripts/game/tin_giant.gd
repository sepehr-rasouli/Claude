class_name TinGiant
extends StaticBody3D
## A wind-up toy as tall as a toadstool, walking round the garden on six tin
## legs. A ribbon trails behind it: the way up. Each of its three catches makes
## it shiver, and only a beetle that holds still stays on.

signal stepped(at: Vector3)
signal trodden(at: Vector3)
signal latched(index: int)
signal shivering(seconds: float)
signal thrown(from: Vector3)
signal sang(semitone: int)
signal carried(distance: float)

const PACE: float = 12.5
const BODY_HEIGHT: float = 25.0
const TURN: float = 0.55
const LEG_UPPER: float = 21.0
const LEG_LOWER: float = 27.0
const STEP_SECONDS: float = 0.62
const STEP_LIFT: float = 7.0
const FOOT_REACH: float = 4.6
const LATCH_REACH: float = 5.0
const WARNING_SECONDS: float = 1.7
const SHIVER_SECONDS: float = 1.3
## Left flank, right flank and nose.
const LATCHES: Array[Vector3] = [Vector3(-14.2, 3.4, 1.0), Vector3(14.2, 3.4, 1.0), Vector3(0.0, 7.7, -23.5)]
const RIBBON_WIDE: float = 6.0
const SLEEP: float = 230.0
const DANCE_SECONDS: float = 14.0
## The tune in semitones, one note each beat. -1 rests.
const TUNE: Array[int] = [7, 12, 16, 12, 14, 11, 7, -1, 9, 12, 17, 16, 14, -1, 12, -1, 7, 12, 16, 19, 17, 16, 14, 11, 12, -1, 7, -1, 12, -1, -1, -1]
const BEAT: float = 0.42
## It stands a while after throwing somebody off, as if it were sorry.
const REST_SECONDS: float = 9.0

## Catches matter only while the story asks for them.
var hunting: bool = false

var _player: BugController
var _height: Callable
var _length: PackedFloat32Array = PackedFloat32Array()
var _along: float = 0.0
var _yaw: float = 0.0
var _time: float = 0.0
var _feet: PackedVector3Array = PackedVector3Array()
var _from: PackedVector3Array = PackedVector3Array()
var _to: PackedVector3Array = PackedVector3Array()
var _stride: PackedFloat32Array = PackedFloat32Array()
var _uppers: MultiMesh
var _lowers: MultiMesh
var _key: Node3D
var _studs: Array[MeshInstance3D] = []
var _latched: Array[bool] = [false, false, false]
var _shiver: float = -1.0
var _dancing: float = 0.0
## Where a beetle that stands still is standing, in the giant's own space.
var _stand_at: Vector3 = Vector3.INF
var _note: int = 0
var _rest: float = 0.0


func setup(player: BugController, height_fn: Callable, flags: Array) -> void:
	_player = player
	_height = height_fn
	collision_layer = GameConfig.LAYER_WORLD
	collision_mask = 0
	SurfaceMeta.tag(self, GameConfig.SurfaceType.PAINTED_ENAMEL)
	var sum: float = 0.0
	for i: int in ChapterData.ROUTE.size():
		_length.append(sum)
		sum += ChapterData.ROUTE[i].distance_to(ChapterData.ROUTE[(i + 1) % ChapterData.ROUTE.size()])
	_length.append(sum)
	_build()
	for i: int in LATCHES.size():
		_latched[i] = flags.has("latch_%d" % i)
		_studs[i].visible = false
	var ahead: Vector2 = _spot(4.0) - _spot(0.0)
	_yaw = atan2(-ahead.x, -ahead.y)
	position = _stand(_spot(0.0))
	rotation.y = _yaw
	for i: int in 6:
		_feet.append(_foot_goal(i, 0.0))
		_from.append(_feet[i])
		_to.append(_feet[i])
		_stride.append(1.0)
	set_awake(false)


## The giant only walks once the story has reached it.
func set_awake(on: bool) -> void:
	visible = on
	set_physics_process(on)
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	collision_layer = GameConfig.LAYER_WORLD if on else 0


func is_aboard() -> bool:
	return visible and _player.ground_body == self


func is_shivering() -> bool:
	return _shiver >= 0.0


func is_latched(index: int) -> bool:
	return _latched[index]


func get_latch(index: int) -> Vector3:
	return global_transform * LATCHES[index]


## The end of the ribbon, or the nearest catch for someone on top.
func get_goal(at: Vector3) -> Vector3:
	if not is_aboard():
		return global_transform * Vector3(0.0, -18.0, 40.0)
	var best: Vector3 = global_position + Vector3.UP * 16.0
	var best_d: float = INF
	for i: int in LATCHES.size():
		if not _latched[i] and at.distance_to(get_latch(i)) < best_d:
			best_d = at.distance_to(get_latch(i))
			best = get_latch(i)
	return best


## Brings the giant to the part of its round nearest to `at`, but no nearer than
## it takes to come walking out of the haze.
func bring_near(at: Vector3) -> void:
	var best: int = 0
	var best_d: float = INF
	for i: int in ChapterData.ROUTE.size():
		var gap: float = ChapterData.ROUTE[i].distance_to(Vector2(at.x, at.z))
		if gap > 130.0 and gap < best_d:
			best_d = gap
			best = i
	place(_length[best] / _length[-1])


## Puts the giant somewhere on its round, from 0 to 1.
func place(share: float) -> void:
	_along = fposmod(share, 1.0) * _length[-1]
	var at: Vector2 = _spot(_along)
	var ahead: Vector2 = _spot(_along + 4.0) - at
	_yaw = atan2(-ahead.x, -ahead.y)
	position = _stand(at)
	rotation = Vector3(0.0, _yaw, 0.0)
	for i: int in 6:
		_feet[i] = _foot_goal(i, 0.0)
		_stride[i] = 1.0


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	var aboard: bool = is_aboard()
	var before: Transform3D = global_transform
	# It stops to shiver.
	if _dancing > 0.0:
		_dancing -= delta
		if (DANCE_SECONDS - _dancing) / BEAT >= float(_note) and _note < TUNE.size():
			if TUNE[_note] >= 0:
				sang.emit(TUNE[_note])
			_note += 1
	elif _rest > 0.0:
		_rest -= delta
	elif _shiver < 0.0:
		# It slows down for somebody reaching for the ribbon.
		var pace: float = 0.55 if not aboard and _player.global_position.distance_to(get_goal(_player.global_position)) < 34.0 else 1.0
		_along = fposmod(_along + PACE * pace * delta, _length[-1])
	var at: Vector2 = _spot(_along)
	var ahead: Vector2 = _spot(_along + 14.0) - at
	_yaw = rotate_toward(_yaw, atan2(-ahead.x, -ahead.y), TURN * delta)
	position = position.lerp(_stand(at), MathNoise.damp(4.0, delta)) if position.distance_to(_stand(at)) < 40.0 else _stand(at)
	var shake: float = 0.0
	if _shiver >= 0.0:
		_shiver += delta
		shake = 0.05 * clampf((_shiver - WARNING_SECONDS) * 4.0, 0.15, 1.0) * sin(_time * 46.0)
	var sway: float = 0.10 * sin((DANCE_SECONDS - _dancing) / BEAT * PI) if _dancing > 0.0 else 0.0
	rotation = Vector3(0.02 * sin(_time * 2.6), _yaw, 0.03 * sin(_time * 1.9) + shake + sway)
	if aboard:
		var local: Vector3 = before.affine_inverse() * _player.global_position
		if _player.wants_to_move():
			_stand_at = Vector3.INF
		elif _stand_at.distance_to(local) < 1.0:
			# Swaying tin would otherwise let it creep downhill.
			local = _stand_at
		else:
			_stand_at = local
		if local.z > 23.0:
			# The ribbon is narrow: lean toward the middle of it.
			local.x *= 1.0 - MathNoise.damp(1.6, delta)
			_stand_at = Vector3.INF
		_player.ride(global_transform * local - _player.global_position)
		carried.emit(before.origin.distance_to(position))
		_tick_shiver()
		_tick_latches()
	elif _shiver > WARNING_SECONDS + SHIVER_SECONDS:
		_shiver = -1.0
	if _player.global_position.distance_to(position) > SLEEP:
		return
	_walk(delta)
	_key.rotation.y = fposmod(_key.rotation.y + delta * (1.1 if _shiver < 0.0 else 7.0), TAU)
	for i: int in _studs.size():
		_studs[i].visible = hunting and not _latched[i]
		_studs[i].scale = Vector3.ONE * (1.0 + 0.16 * sin(_time * 5.0))


func _tick_latches() -> void:
	if not hunting or _shiver >= 0.0:
		return
	for i: int in LATCHES.size():
		if not _latched[i] and _player.global_position.distance_to(get_latch(i)) < LATCH_REACH:
			_latched[i] = true
			latched.emit(i)
			if _latched.has(false):
				_shiver = 0.0
				shivering.emit(WARNING_SECONDS)
			return


func _tick_shiver() -> void:
	if _shiver < 0.0:
		return
	if _shiver > WARNING_SECONDS + SHIVER_SECONDS:
		_shiver = -1.0
	elif _shiver > WARNING_SECONDS and _player.wants_to_move():
		_shiver = -1.0
		_rest = REST_SECONDS
		thrown.emit(global_position)


## All catches open: it stops, spins its key and sways to its own tune.
func dance() -> void:
	_dancing = DANCE_SECONDS
	_note = 0


func is_dancing() -> bool:
	return _dancing > 0.0


# Tripods take turns. A planted foot stays where it is until it is left behind.
func _walk(delta: float) -> void:
	var inverse: Transform3D = global_transform.affine_inverse()
	for i: int in 6:
		if _stride[i] < 1.0:
			_stride[i] = minf(_stride[i] + delta / STEP_SECONDS, 1.0)
			var u: float = smoothstep(0.0, 1.0, _stride[i])
			_feet[i] = _from[i].lerp(_to[i], u) + Vector3.UP * STEP_LIFT * sin(u * PI)
			if _stride[i] >= 1.0:
				stepped.emit(_to[i])
				if not is_aboard() and _player.global_position.distance_to(_to[i]) < FOOT_REACH:
					trodden.emit(_to[i])
		elif _shiver < 0.0 and _dancing <= 0.0 and _may_step(i) and Vector2(_feet[i].x, _feet[i].z).distance_to(_flat(_foot_goal(i, 0.0))) > 7.0:
			_from[i] = _feet[i]
			_to[i] = _foot_goal(i, 8.0)
			_stride[i] = 0.0
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var hip: Vector3 = Vector3(side * 11.0, -1.0, [-12.0, 0.0, 12.0][i >> 1])
		var foot: Vector3 = inverse * _feet[i]
		var knee: Vector3 = BugRigIK.solve_two_bone_ik(hip, foot, Vector3(side * 0.8, 1.0, 0.0), LEG_UPPER, LEG_LOWER)
		_uppers.set_instance_transform(i, BugRigIK._segment(hip, knee))
		_lowers.set_instance_transform(i, BugRigIK._segment(knee, foot))


func _may_step(index: int) -> bool:
	for i: int in 6:
		if (i % 2 == (i >> 1) % 2) != (index % 2 == (index >> 1) % 2) and _stride[i] < 1.0:
			return false
	return true


func _foot_goal(index: int, lead: float) -> Vector3:
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var out: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(side * 27.0, 0.0, [-22.0, 0.0, 22.0][index >> 1] - lead)
	var at: Vector3 = position + out
	return Vector3(at.x, float(_height.call(at.x, at.z)) + 0.3, at.z)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _spot(along: float) -> Vector2:
	var way: float = fposmod(along, _length[-1])
	var i: int = clampi(_length.bsearch(way, false) - 1, 0, ChapterData.ROUTE.size() - 1)
	return ChapterData.ROUTE[i].lerp(ChapterData.ROUTE[(i + 1) % ChapterData.ROUTE.size()], (way - _length[i]) / (_length[i + 1] - _length[i]))


func _stand(at: Vector2) -> Vector3:
	# The middle of the ground under all six feet, so small bumps do not show.
	var sum: float = 0.0
	for i: int in 4:
		var side: Vector2 = Vector2.from_angle(float(i) * TAU / 4.0) * 20.0
		sum += float(_height.call(at.x + side.x, at.y + side.y))
	return Vector3(at.x, sum * 0.25 + BODY_HEIGHT, at.y)


func _build() -> void:
	var red: Color = Color("d8402e")
	var cream: Color = Color("ffe9c4")
	var blue: Color = Color("2f6f9a")
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	# Two pressed halves with a seam between them, a collar and a round head.
	CreatureMeshes.ball(soup, Vector3(0.0, 1.0, 3.0), Vector3(14.5, 12.0, 19.0), red, 26, 14, Color("a82c20"))
	CreatureMeshes.ball(soup, Vector3(0.0, -0.4, 3.0), Vector3(15.3, 2.0, 19.8), Color("e0b048"), 26, 6)
	CreatureMeshes.ball(soup, Vector3(0.0, 1.2, -18.0), Vector3(9.6, 8.6, 8.4), cream, 20, 12, Color("d8b888"))
	for side: float in [-1.0, 1.0]:
		CreatureMeshes.ball(soup, Vector3(side * 5.0, 4.2, -24.0), Vector3(3.4, 3.8, 2.2), Color.WHITE, 14, 8, Color("e8e4d8"))
		CreatureMeshes.ball(soup, Vector3(side * 4.7, 4.0, -25.7), Vector3(1.7, 2.1, 0.9), Color("20242c"), 12, 7)
		CreatureMeshes.ball(soup, Vector3(side * 7.4, -0.8, -23.0), Vector3(1.9, 1.4, 1.3), Color("ef8a7a"), 10, 6)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(side * 3.6, 8.6, -19.0), Vector3(side * 6.0, 15.0, -22.0), Vector3(side * 8.4, 17.0, -25.0)]), PackedFloat32Array([0.7, 0.5, 0.5]), 7, blue, blue)
		CreatureMeshes.ball(soup, Vector3(side * 8.6, 17.2, -25.4), Vector3.ONE * 1.5, Color("ffd257"), 10, 7)
		for spot: Vector2 in [Vector2(6.4, -5.0), Vector2(8.0, 4.0), Vector2(5.4, 13.0)]:
			var y: float = 12.0 * sqrt(maxf(1.0 - pow(spot.x / 14.5, 2.0) - pow((spot.y - 3.0) / 19.0, 2.0), 0.0)) + 0.9
			CreatureMeshes.ball(soup, Vector3(side * spot.x, y, spot.y), Vector3(2.6, 0.7, 2.6), cream, 14, 6)
	# A painted smile.
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-3.4, -1.0, -25.6), Vector3(-1.6, -2.5, -26.0), Vector3(0.0, -2.9, -26.0), Vector3(1.6, -2.5, -26.0), Vector3(3.4, -1.0, -25.6)]), PackedFloat32Array([0.4, 0.5, 0.5, 0.5, 0.4]), 6, Color("8a2a20"), Color("8a2a20"))
	# The ribbon: flat, wide, and long enough to drag through the grass.
	var ribbon: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(ribbon, PackedVector3Array([Vector3(0.0, 5.0, 19.0), Vector3(0.0, 1.0, 26.0), Vector3(0.0, -9.0, 33.0), Vector3(0.0, -18.0, 40.0), Vector3(0.0, -BODY_HEIGHT - 4.5, 52.0)]), PackedFloat32Array([0.9, 0.8, 0.8, 0.8, 0.9]), 10, blue.lightened(0.15), blue.lightened(0.45))
	for i: int in ribbon.verts.size():
		ribbon.verts[i].x *= RIBBON_WIDE
		ribbon.normals[i] = (ribbon.normals[i] * Vector3(1.0 / RIBBON_WIDE, 1.0, 1.0)).normalized()
	soup.verts.append_array(ribbon.verts)
	soup.normals.append_array(ribbon.normals)
	soup.colors.append_array(ribbon.colors)
	soup.uvs.append_array(ribbon.uvs)
	var mesh: ArrayMesh = soup.to_mesh()
	var paint: StandardMaterial3D = MeshUtils.vertex_color_material(0.24, 0.15)
	MeshUtils.add_mesh_instance(self, mesh, paint, "Tin")
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	_key = Node3D.new()
	_key.name = "Key"
	_key.position = Vector3(0.0, 12.6, 6.0)
	add_child(_key)
	var key: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(key, PackedVector3Array([Vector3.ZERO, Vector3(0.0, 5.0, 0.0)]), PackedFloat32Array([1.0, 1.0]), 10, Color("b8862c"), Color("e8bc58"))
	for side: float in [-1.0, 1.0]:
		CreatureMeshes.ring(key, Vector3(side * 3.0, 7.4, 0.0), 2.9, 0.75, Color("e8bc58"))
	MeshUtils.add_mesh_instance(_key, key.to_mesh(), paint, "Brass")
	for spot: Vector3 in LATCHES:
		var stud: MeshUtils.Soup = MeshUtils.Soup.new()
		CreatureMeshes.ball(stud, Vector3.ZERO, Vector3.ONE * 1.5, Color("fff2b0"), 12, 8, Color("ffb62e"))
		_studs.append(MeshUtils.add_mesh_instance(self, stud.to_mesh(), CreatureMeshes.glow_material(), "Catch", Transform3D(Basis.IDENTITY, spot)))
	_uppers = _leg_pool(BugRigIK._segment_mesh(1.5, 1.1), paint, "Uppers")
	_lowers = _leg_pool(BugRigIK._segment_mesh(1.1, 1.6), paint, "Lowers")


func _leg_pool(mesh: ArrayMesh, material: Material, node_name: String) -> MultiMesh:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = 6
	multi.custom_aabb = AABB(Vector3(-60.0, -50.0, -60.0), Vector3(120.0, 100.0, 120.0))
	for i: int in 6:
		multi.set_instance_color(i, Color("3f86b4"))
	var pool: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pool.name = node_name
	pool.multimesh = multi
	pool.material_override = material
	add_child(pool)
	return multi
