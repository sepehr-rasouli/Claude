class_name Hidelings
extends Node3D
## Hide and seek with 36 seed folk. Five kinds of hiding place, each told apart
## from plain lawn by something odd: a ring of pebbles, a leaf that hops away,
## three little bells in a row, a set of pins, and a bud that opens for those
## who keep still. Found ones move to the camp and bounce there.

signal found(index: int, at: Vector3)
signal giggled(at: Vector3)
signal chimed(note: int, at: Vector3)
signal hopped(at: Vector3)
signal toppled(at: Vector3)

const WAKE: float = 110.0
const GIGGLE_RADIUS: float = 42.0
const SIGHT: float = 130.0
const TOUCH: float = 3.4
const HOPS: int = 3
const CHIME_SECONDS: float = 9.0
const STILL_SECONDS: float = 2.2
const PIN_SPEED: float = 24.0
const JOY_SECONDS: float = 2.6
const COLORS: Array[Color] = [Color("e8b04a"), Color("d8705a"), Color("7fae5a"), Color("7a9ad8"), Color("c88ac8"), Color("e8dcc0")]

var _player: BugController
var _height: Callable
var _places: Array[Node3D] = []
var _parts: Array[Array] = []
var _state: Array[int] = []
var _clock: PackedFloat32Array = PackedFloat32Array()
var _done: Array[bool] = []
var _close: Array[int] = []
var _sorted_at: Vector3 = Vector3.INF
var _time: float = 0.0
var _giggle: float = 3.0
var _crowd: MultiMesh
var _crowd_at: Array[Transform3D] = []
var _hero: MeshInstance3D
var _hero_age: float = 99.0
var _hero_at: Vector3 = Vector3.ZERO


func setup(world: WorldRoot, clearings: Array[Vector3], camp: Vector3, flags: Array) -> void:
	_player = world.player
	_height = world.sample_height
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7071
	var spots: Array[Vector2] = []
	for i: int in HideData.COUNT:
		var inner: bool = i < HideData.INNER
		var spot: Vector2 = Vector2.ZERO
		for attempt: int in 40:
			spot = PropsBuilder._free_spot(rng, 195.0 if inner else LandmarkData.WORLD_HALF - 46.0, clearings, 0.0 if inner else 205.0)
			if spots.all(func(other: Vector2) -> bool: return other.distance_to(spot) > HideData.APART):
				break
		spots.append(spot)
		var place: Node3D = Node3D.new()
		place.name = "Place%d" % i
		place.position = Vector3(spot.x, world.sample_height(spot.x, spot.y), spot.y)
		place.rotation.y = rng.randf() * TAU
		add_child(place)
		_places.append(place)
		_parts.append([])
		_state.append(0)
		_clock.append(0.0)
		_done.append(flags.has("hide_%d" % i))
		if not _done[i]:
			_build_place(i)
	_build_crowd(camp, world)
	_hero = MeshUtils.add_mesh_instance(self, _seed_mesh(Color.WHITE), _tinted(), "Found")
	_hero.scale = Vector3.ONE * 1.5
	_hero.visible = false


static func kind_of(index: int) -> HideData.Kind:
	return (index * 3 + index / 5) % HideData.Kind.size() as HideData.Kind


func count() -> int:
	return _done.count(true)


func get_spot(index: int) -> Vector3:
	return _places[index].position


func is_found(index: int) -> bool:
	return _done[index]


## Somewhere near the nearest hiding place, not the place itself.
func hint(at: Vector3) -> Vector3:
	var best: int = -1
	for i: int in _places.size():
		if not _done[i] and (best < 0 or at.distance_squared_to(_places[i].position) < at.distance_squared_to(_places[best].position)):
			best = i
	if best < 0:
		return Vector3.INF
	var angle: float = float(best) * 2.4
	return _places[best].position + Vector3(cos(angle) * 15.0, 8.0, sin(angle) * 15.0)


## Hiding places close enough for a keen eye.
func near(at: Vector3, reach: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in _places.size():
		if not _done[i] and at.distance_to(_places[i].position) < reach:
			out.append(_places[i].position + Vector3.UP * 3.0)
	return out


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	var at: Vector3 = _player.global_position
	_tick_hero(delta)
	_tick_crowd(at)
	if at.distance_squared_to(_sorted_at) > 400.0:
		_sorted_at = at
		_close.clear()
		for i: int in _places.size():
			if not _done[i] and at.distance_squared_to(_places[i].position) < WAKE * WAKE:
				_close.append(i)
	if _player.move_state == BugController.MoveState.RAPPEL:
		return
	_giggle -= delta
	var nearest: float = INF
	var who: Vector3 = Vector3.ZERO
	for i: int in _close:
		if _done[i]:
			continue
		var gap: float = at.distance_to(_places[i].position)
		if gap < nearest:
			nearest = gap
			who = _places[i].position
		match kind_of(i):
			HideData.Kind.RING:
				if gap < TOUCH:
					_find(i)
			HideData.Kind.HOPPER:
				_tick_hopper(i, delta)
			HideData.Kind.CHIMES:
				_tick_chimes(i, at, delta)
			HideData.Kind.PINS:
				_tick_pins(i, at, delta)
			HideData.Kind.SHY:
				_tick_shy(i, gap, delta)
	if nearest < GIGGLE_RADIUS and _giggle <= 0.0:
		_giggle = randf_range(5.0, 8.0)
		giggled.emit(who)


func _find(index: int) -> void:
	_done[index] = true
	_hero_at = _places[index].position
	_hero_age = 0.0
	(_hero.material_override as StandardMaterial3D).albedo_color = COLORS[index % COLORS.size()]
	for child: Node in _places[index].get_children():
		child.queue_free()
	_parts[index] = []
	_crowd.visible_instance_count = count()
	found.emit(index, _hero_at)


# A leaf with feet. It lets you come close, and then it does not.
func _tick_hopper(i: int, delta: float) -> void:
	var leaf: Node3D = _parts[i][0]
	var gap: float = _player.global_position.distance_to(leaf.global_position)
	if _clock[i] > 0.0:
		_clock[i] = maxf(_clock[i] - delta, 0.0)
		var u: float = 1.0 - _clock[i] / 0.5
		var from: Vector3 = leaf.get_meta(&"from")
		var to: Vector3 = leaf.get_meta(&"to")
		leaf.global_position = from.lerp(to, u) + Vector3.UP * 6.0 * sin(u * PI)
		leaf.rotation.x = -TAU * u
		return
	leaf.rotation.z = 0.12 * sin(_time * 5.0) if gap < 30.0 else 0.0
	if gap > (9.0 if _state[i] < HOPS else TOUCH):
		return
	if _state[i] >= HOPS:
		_places[i].position = leaf.global_position
		_find(i)
		return
	_state[i] += 1
	_clock[i] = 0.5
	var away: Vector3 = (leaf.global_position - _player.global_position) * Vector3(1.0, 0.0, 1.0)
	away = (away.normalized() if away.length() > 0.1 else Vector3.RIGHT).rotated(Vector3.UP, randf_range(-0.6, 0.6)) * 22.0
	var goal: Vector3 = leaf.global_position + away
	var edge: float = LandmarkData.WORLD_HALF - 12.0
	goal = Vector3(clampf(goal.x, -edge, edge), 0.0, clampf(goal.z, -edge, edge))
	goal.y = float(_height.call(goal.x, goal.z))
	leaf.set_meta(&"from", leaf.global_position)
	leaf.set_meta(&"to", goal)
	hopped.emit(leaf.global_position)


# Low, middle, high: touch them in that order before the first one stops ringing.
func _tick_chimes(i: int, at: Vector3, delta: float) -> void:
	_clock[i] = maxf(_clock[i] - delta, 0.0)
	if _clock[i] <= 0.0 and _state[i] > 0:
		_state[i] = 0
	for k: int in 3:
		var bell: Node3D = _parts[i][k]
		var base: Vector3 = bell.global_position
		var ringing: bool = k < _state[i]
		bell.rotation.x = 0.3 * sin(_time * 18.0) if ringing else 0.0
		if Vector2(at.x - base.x, at.z - base.z).length() > 2.8 or absf(at.y - base.y) > 7.0:
			bell.set_meta(&"hit", false)
			continue
		if bool(bell.get_meta(&"hit", false)):
			continue
		bell.set_meta(&"hit", true)
		chimed.emit(k, base)
		if k == _state[i]:
			_state[i] += 1
			_clock[i] = CHIME_SECONDS
			if _state[i] == 3:
				_find(i)
				return
		elif k > _state[i]:
			_state[i] = 0


# Three acorn pins. Walking into them does nothing. Rolling does.
func _tick_pins(i: int, at: Vector3, delta: float) -> void:
	if _clock[i] > 0.0:
		_clock[i] += delta
		for k: int in 3:
			var pin: Node3D = _parts[i][k]
			pin.rotation.x = -1.5 * minf(_clock[i] * 3.0, 1.0)
			pin.position += Vector3(float(k - 1) * 5.0, 0.0, 7.0) * delta
		if _clock[i] > 0.6:
			_find(i)
		return
	var flat: Vector3 = (at - _places[i].position) * Vector3(1.0, 0.25, 1.0)
	if flat.length() < 6.0 and _player.velocity.length() > PIN_SPEED and (_player.is_rolling() or _player.mounted):
		_places[i].rotation.y = atan2(_player.velocity.x, _player.velocity.z)
		_clock[i] = 0.01
		toppled.emit(_places[i].position)


# A closed bud. Footsteps keep it shut.
func _tick_shy(i: int, gap: float, delta: float) -> void:
	var calm: bool = gap < 13.0 and _player.velocity.length() < 1.5
	_clock[i] = clampf(_clock[i] + (delta if calm else -2.0 * delta), 0.0, STILL_SECONDS)
	var open: float = _clock[i] / STILL_SECONDS
	for k: int in 5:
		(_parts[i][k] as Node3D).rotation.x = lerpf(0.0, 1.15, smoothstep(0.0, 1.0, open))
	if open >= 1.0:
		_find(i)


func _tick_hero(delta: float) -> void:
	if not _hero.visible and _hero_age > JOY_SECONDS:
		return
	_hero_age += delta
	_hero.visible = _hero_age < JOY_SECONDS
	var hop: float = absf(sin(_hero_age * 7.0)) * 2.4 * clampf(1.9 - _hero_age, 0.0, 1.0)
	var leave: float = maxf(_hero_age - 1.9, 0.0)
	_hero.position = _hero_at + Vector3.UP * (1.2 + hop + leave * leave * 90.0)
	_hero.rotation.y = _hero_age * (3.0 + leave * 30.0)


func _tick_crowd(at: Vector3) -> void:
	if _crowd.visible_instance_count == 0 or at.distance_to(_crowd_at[0].origin) > 110.0:
		return
	for i: int in _crowd.visible_instance_count:
		var beat: float = _time * (4.0 + 0.5 * float(i % 4)) + float(i) * 1.7
		_crowd.set_instance_transform(i, _crowd_at[i].translated(Vector3.UP * 0.9 * maxf(sin(beat), 0.0)))


func _build_crowd(camp: Vector3, world: WorldRoot) -> void:
	_crowd = MultiMesh.new()
	_crowd.transform_format = MultiMesh.TRANSFORM_3D
	_crowd.use_colors = true
	_crowd.mesh = _seed_mesh(Color.WHITE)
	_crowd.instance_count = HideData.COUNT
	for i: int in HideData.COUNT:
		# Three rows of an open circle around the camp.
		var row: int = i % 3
		var angle: float = 0.5 + 2.9 * float(i / 3) / 11.0
		var out: float = 15.5 + 2.1 * float(row)
		var x: float = camp.x + cos(angle) * out
		var z: float = camp.z + sin(angle) * out
		var size: float = 0.52 + 0.24 * MathNoise.hash01(i, 3, 44)
		var spot: Transform3D = Transform3D(Basis(Vector3.UP, atan2(x - camp.x, z - camp.z) + PI).scaled(Vector3.ONE * size), Vector3(x, world.sample_height(x, z) + size, z))
		_crowd_at.append(spot)
		_crowd.set_instance_transform(i, spot)
		_crowd.set_instance_color(i, COLORS[i % COLORS.size()])
	_crowd.visible_instance_count = count()
	_crowd.custom_aabb = AABB(camp - Vector3.ONE * 30.0, Vector3.ONE * 60.0)
	var pool: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pool.name = "Crowd"
	pool.multimesh = _crowd
	pool.material_override = CreatureMeshes.body_material()
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.visibility_range_end = 120.0
	add_child(pool)


func _tinted() -> StandardMaterial3D:
	return MeshUtils.vertex_color_material(0.7)


## A seed with a leaf on its head, two eyes and very little else.
static func _seed_mesh(color: Color) -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(soup, Vector3(0.0, 0.0, 0.0), Vector3(0.85, 1.05, 0.8), color, 12, 8, color.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		CreatureMeshes.ball(soup, Vector3(0.3 * side, 0.22, -0.7), Vector3(0.15, 0.2, 0.1), Color("1c1a22"), 7, 5)
		CreatureMeshes.ball(soup, Vector3(0.35 * side, -1.0, 0.0), Vector3(0.24, 0.16, 0.34), color.darkened(0.4), 6, 4)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 0.95, 0.0), Vector3(0.0, 1.5, 0.0)]), PackedFloat32Array([0.08, 0.06]), 5, Color("5f9a3a"), Color("5f9a3a"))
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_leaf(soup, Vector3(0.0, 1.45, 0.0), Vector3(1.0 * side, 1.9, 0.0), Vector3.UP, 0.32, 0.12, Color("5f9a3a"), Color("a4d860"), 4)
	return soup.to_mesh()


func _piece(index: int, soup: MeshUtils.Soup, at: Vector3, glow: bool = false) -> MeshInstance3D:
	var part: MeshInstance3D = MeshUtils.add_mesh_instance(_places[index], soup.to_mesh(), CreatureMeshes.glow_material() if glow else CreatureMeshes.body_material(), "Part", Transform3D(Basis.IDENTITY, at))
	part.visibility_range_end = SIGHT
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts[index].append(part)
	return part


# Height of the ground under a point given in the place's own space.
func _under(index: int, x: float, z: float) -> float:
	var at: Vector3 = _places[index].transform * Vector3(x, 0.0, z)
	return float(_height.call(at.x, at.z)) - _places[index].position.y


func _build_place(index: int) -> void:
	match kind_of(index):
		HideData.Kind.RING:
			var ring: MeshUtils.Soup = MeshUtils.Soup.new()
			for k: int in 9:
				var angle: float = TAU * float(k) / 9.0
				var x: float = cos(angle) * 5.6
				var z: float = sin(angle) * 5.6
				MeshUtils.add_rock(ring, Vector3(x, _under(index, x, z) + 0.6, z), Vector3(1.0, 1.2, 1.0), 60 + k, Color("f4efe2") if k % 2 == 0 else Color("d8705a"), 7, 4)
			_piece(index, ring, Vector3.ZERO)
		HideData.Kind.HOPPER:
			var leaf: MeshUtils.Soup = MeshUtils.Soup.new()
			CreatureMeshes.ball(leaf, Vector3(0.0, 1.5, 0.0), Vector3(1.7, 1.5, 1.7), Color("6fb03a"), 10, 6, Color("3f7a2a"))
			for k: int in 6:
				var angle: float = TAU * float(k) / 6.0
				MeshUtils.add_leaf(leaf, Vector3(0.0, 2.6, 0.0), Vector3(cos(angle) * 3.0, 3.6, sin(angle) * 3.0), Vector3.UP, 0.9, 0.3, Color("4f8f30"), Color("b8e068"), 5)
			for side: float in [-1.0, 1.0]:
				CreatureMeshes.ball(leaf, Vector3(0.65 * side, 0.2, -0.3), Vector3(0.4, 0.3, 0.6), Color("8a5a30"), 7, 4)
				CreatureMeshes.ball(leaf, Vector3(0.55 * side, 1.7, -1.5), Vector3(0.24, 0.32, 0.16), Color("1c1a22"), 7, 5)
			_piece(index, leaf, Vector3.ZERO)
		HideData.Kind.CHIMES:
			for k: int in 3:
				var bell: MeshUtils.Soup = MeshUtils.Soup.new()
				var tall: float = 7.4 - 1.7 * float(k)
				var tint: Color = [Color("4f7ad8"), Color("58b8a8"), Color("f0c850")][k]
				MeshUtils.add_tube(bell, PackedVector3Array([Vector3.ZERO, Vector3(0.3, tall * 0.7, 0.0), Vector3(1.3, tall, 0.0)]), PackedFloat32Array([0.3, 0.22, 0.14]), 6, Color("5f8f3a"), Color("8fb85a"))
				MeshUtils.add_lathe(bell, PackedVector2Array([Vector2(0.0, -2.0), Vector2(1.25, -2.2), Vector2(0.95, -1.2), Vector2(0.6, -0.3), Vector2(0.0, 0.1)]), 12, tint, tint.lightened(0.4), Vector3(1.3, tall, 0.0))
				var x: float = -6.5 + 6.5 * float(k)
				_piece(index, bell, Vector3(x, _under(index, x, 0.0), 0.0))
		HideData.Kind.PINS:
			for k: int in 3:
				var pin: MeshUtils.Soup = MeshUtils.Soup.new()
				MeshUtils.add_lathe(pin, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.7, 0.1), Vector2(1.15, 1.3), Vector2(0.5, 3.0), Vector2(0.72, 3.9), Vector2(0.0, 4.6)]), 12, Color("f4efe2"), Color("fffaf0"))
				MeshUtils.add_lathe(pin, PackedVector2Array([Vector2(0.56, 2.75), Vector2(0.62, 3.0), Vector2(0.58, 3.25)]), 12, Color("d8402e"), Color("d8402e"))
				var x: float = float(k - 1) * 2.3
				var z: float = 1.6 if k != 1 else -0.4
				_piece(index, pin, Vector3(x, _under(index, x, z), z))
		HideData.Kind.SHY:
			for k: int in 5:
				var petal: MeshUtils.Soup = MeshUtils.Soup.new()
				MeshUtils.add_leaf(petal, Vector3(0.0, 0.0, 0.5), Vector3(0.0, 4.4, 0.25), Vector3.BACK, 1.25, 0.5, Color("8a4fc0"), Color("f0b8f0"), 6)
				var part: MeshInstance3D = _piece(index, petal, Vector3(0.0, 1.0, 0.0), true)
				part.basis = Basis(Vector3.UP, TAU * float(k) / 5.0)
				part.rotation_order = EULER_ORDER_YXZ
