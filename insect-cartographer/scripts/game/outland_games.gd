class_name OutlandGames
extends Node3D
## Things to do in the outer lands: caps that sing, blueberries that roll,
## ripe strawberries that heal, and the crates, flags and torn pages to find.

signal picked(kind: String, index: int)
signal cap_bounced(index: int)
signal melody_changed(text: String)
signal melody_done
signal berry_home(index: int)

const NOTES: Array[float] = [1.0, 1.25, 1.5, 2.0]
const CAP_HEIGHT: float = 5.0
const CAP_RADIUS: float = 4.8
const CAP_SPEED: float = 92.0
const TUNE: Array[int] = [0, 2, 1, 3, 2]
const FIRST_NOTES: int = 3
const NOTE_SECONDS: float = 0.62
const LISTEN_RADIUS: float = 34.0
const BALL_RADIUS: float = 3.2
const BASKET_RADIUS: float = 5.6
const PICK_REACH: float = 4.6

var _world: DioramaBuilder
var _player: BugController
var _time: float = 0.0
var _awake: Dictionary[String, bool] = {}

var _caps: Array[Node3D] = []
var _halos: Array[Node3D] = []
var _cap_glow: PackedFloat32Array = PackedFloat32Array()
var _cap_lock: float = 0.0
var _choir_on: bool = false
var _length: int = FIRST_NOTES
var _heard: int = 0
var _playing: int = -1
var _note_wait: float = 0.0
var _idle: float = 0.0

var _balls: Array[Node3D] = []
var _ball_velocity: PackedVector3Array = PackedVector3Array()
var _ball_done: Array[bool] = []

var _pickups: Dictionary[String, Array] = {}


func setup(world: DioramaBuilder, pond: PondLife) -> void:
	_world = world
	_player = world.player
	var points: Dictionary[String, Vector3] = world.outlands.points
	for i: int in LawnLayout.SONG_CAPS.size():
		_build_cap(i)
	for i: int in LawnLayout.BALLS.size():
		_build_ball(i)
	_build_basket()
	var crates: Array[Node3D] = []
	for index: int in LawnLayout.CARGO_PADS:
		crates.append(_pickup(pond.get_pad_top(index) + Vector3.UP * 1.4, _crate_mesh()))
	var flags: Array[Node3D] = []
	for i: int in 3:
		flags.append(_pickup(points["flag_%d" % i] + Vector3.UP * 0.8, _flag_mesh()))
	var pages: Array[Node3D] = []
	for page: Dictionary in PageData.PAGES:
		var at: Vector3 = _at(page["pos"], 1.8)
		if not str(page["on"]).is_empty():
			at = points[page["on"]]
			if page["on"] == "brickfall":
				at += Vector3(10.0, -3.0, 0.0)
			elif page["on"] == "frog":
				at += Vector3(-4.0, 0.2, -7.6)
			elif page["on"] == "flag_2":
				at += Vector3(0.6, 14.0, 6.0)
			elif page["on"] != "elder_gills":
				at += Vector3.UP * 1.4
		pages.append(_pickup(at, LawnItems._letter_mesh()))
	var snacks: Array[Node3D] = []
	for spot: Vector2 in LawnLayout.SNACKS:
		snacks.append(_pickup(_at(spot, 2.6), _snack_mesh()))
	_pickups = {"cargo": crates, "flag": flags, "page": pages, "snack": snacks}


## Shows what quests and flags still leave to find.
func sync(quests: Dictionary, flags: Array) -> void:
	for kind: String in ["cargo", "flag", "page"]:
		var open: bool = kind == "page" or int(quests.get("cargo" if kind == "cargo" else "flags", 0)) == 1
		for i: int in _pickups[kind].size():
			(_pickups[kind][i] as Node3D).visible = open and not flags.has("%s_%d" % [kind, i])
	var singing: bool = int(quests.get("melody", 0)) == 1
	if singing and not _choir_on:
		_restart_tune(FIRST_NOTES)
	_choir_on = singing
	for i: int in _balls.size():
		if flags.has("berry_%d" % i) and not _ball_done[i]:
			_rest_in_basket(i)


func respawn_snacks() -> void:
	for snack: Node3D in _pickups["snack"]:
		snack.visible = true


## Nearest open thing of a kind, or Vector3.INF.
## The torn page nearest to `from` that is still out there, or -1.
func nearest_page(from: Vector3) -> int:
	var best: int = -1
	var pages: Array = _pickups["page"]
	for i: int in pages.size():
		var page: Node3D = pages[i]
		if page.visible and (best < 0 or from.distance_squared_to(page.global_position) < from.distance_squared_to((pages[best] as Node3D).global_position)):
			best = i
	return best


## Somewhere near that page. The riddle has to do the rest.
func page_area(index: int) -> Vector3:
	var angle: float = float(index) * 2.4
	return (_pickups["page"][index] as Node3D).global_position + Vector3(cos(angle), 0.0, sin(angle)) * 18.0


func nearest(kind: String, from: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	var spots: PackedVector3Array = PackedVector3Array()
	match kind:
		"melody":
			spots.append((_caps[1].position + _caps[2].position) * 0.5 + Vector3.UP * 8.0)
		"berry":
			for i: int in _balls.size():
				if not _ball_done[i]:
					spots.append(_balls[i].position + Vector3.UP * 4.0)
		"cargo", "flag":
			for item: Node3D in _pickups[kind]:
				if item.visible:
					spots.append(item.position)
	for spot: Vector3 in spots:
		if from.distance_squared_to(spot) < from.distance_squared_to(best):
			best = spot
	return best


func get_pickup(kind: String, index: int) -> Node3D:
	return _pickups[kind][index]


func get_ball(index: int) -> Node3D:
	return _balls[index]


func get_cap_top(index: int) -> Vector3:
	return _caps[index].position + Vector3.UP * CAP_HEIGHT


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	var at: Vector3 = _player.global_position
	_tick_pickups(at)
	if at.distance_to(_caps[1].position) < 90.0:
		_tick_caps(at, delta)
		_tick_choir(at, delta)
	if at.distance_to(_at(LawnLayout.BASKET, 0.0)) < 110.0:
		for i: int in _balls.size():
			if not _ball_done[i]:
				_tick_ball(i, at, delta)


# --- Finding ---------------------------------------------------------------

func _tick_pickups(at: Vector3) -> void:
	for kind: String in _pickups:
		var items: Array = _pickups[kind]
		for i: int in items.size():
			var item: Node3D = items[i]
			if not item.visible:
				continue
			var gap: float = at.distance_squared_to(item.position)
			if gap > 8100.0:
				continue
			item.rotation.y = _time * 1.3 + float(i)
			if gap < PICK_REACH * PICK_REACH:
				item.visible = false
				picked.emit(kind, i)


# --- The hollow choir ------------------------------------------------------

func _tick_caps(at: Vector3, delta: float) -> void:
	_cap_lock = maxf(_cap_lock - delta, 0.0)
	for i: int in _caps.size():
		_cap_glow[i] = maxf(_cap_glow[i] - delta * 1.7, 0.0)
		_halos[i].visible = _cap_glow[i] > 0.02
		_caps[i].scale = Vector3(1.0 + 0.05 * _cap_glow[i], 1.0 - 0.10 * _cap_glow[i], 1.0 + 0.05 * _cap_glow[i])
		var top: Vector3 = get_cap_top(i)
		if _cap_lock > 0.0 or Vector2(at.x - top.x, at.z - top.z).length() > CAP_RADIUS or absf(at.y - top.y) > 1.8 or _player.velocity.y > 20.0:
			continue
		_cap_lock = 0.35
		_sing(i)
		_player.launch(_player.velocity * Vector3(0.55, 0.0, 0.55) + Vector3.UP * CAP_SPEED, 0.25)
		cap_bounced.emit(i)
		if _choir_on and _playing < 0:
			_answer(i)


func _sing(index: int) -> void:
	_cap_glow[index] = 1.0
	ProceduralAudio.play_sfx("mus_bell", NOTES[index], 1.0)


func _tick_choir(at: Vector3, delta: float) -> void:
	if not _choir_on or at.distance_to(_caps[1].position) > LISTEN_RADIUS + 12.0:
		return
	if _playing >= 0:
		_note_wait -= delta
		if _note_wait > 0.0:
			return
		if _playing >= _length:
			_playing = -1
			_idle = 0.0
			melody_changed.emit("Your turn: %d notes" % _length)
			return
		_sing(TUNE[_playing])
		_playing += 1
		_note_wait = NOTE_SECONDS
		return
	_idle += delta
	if _idle > 11.0:
		_restart_tune(_length)


func _answer(index: int) -> void:
	_idle = 0.0
	if TUNE[_heard] != index:
		melody_changed.emit("That was not the tune. Listen again")
		_restart_tune(_length)
		_note_wait = 1.8
		return
	_heard += 1
	if _heard < _length:
		melody_changed.emit("%d of %d notes" % [_heard, _length])
		return
	if _length < TUNE.size():
		_restart_tune(_length + 1)
		_note_wait = 1.8
		melody_changed.emit("Yes! And one more note")
		return
	_choir_on = false
	melody_done.emit()


func _restart_tune(length: int) -> void:
	_length = length
	_heard = 0
	_playing = 0
	_note_wait = 1.0


func _build_cap(index: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "SingingCap%d" % index
	root.position = _at(LawnLayout.SONG_CAPS[index], 0.0)
	add_child(root)
	var hue: Color = [Color("4f6fd0"), Color("3fa6b8"), Color("9a6fd8"), Color("e07fb0")][index]
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3.DOWN, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 3.6, 0.0)]), PackedFloat32Array([1.9, 1.4, 1.5]), 12, Color("d9d0e4"), Color("f1ebf5"))
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.3, 3.2), Vector2(4.9, 3.3), Vector2(5.2, 3.8), Vector2(4.6, 4.7), Vector2(2.6, 5.0), Vector2(0.0, CAP_HEIGHT)]), 24, hue.darkened(0.25), hue.lightened(0.15))
	for i: int in index + 1:
		var turn: float = TAU * float(i) / float(index + 1)
		CreatureMeshes.ball(soup, Vector3(cos(turn) * 1.9, 5.02, sin(turn) * 1.9) if index > 0 else Vector3(0.0, 5.02, 0.0), Vector3(0.7, 0.16, 0.7), Color("fff6dc"), 10, 4, Color("fff6dc"))
	MeshUtils.add_solid(root, soup.to_mesh(), CreatureMeshes.body_material(), "Cap", GameConfig.SurfaceType.DAMP_MOSS)
	var halo: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(halo, PackedVector2Array([Vector2(5.35, 3.6), Vector2(6.3, 4.3), Vector2(6.1, 4.6), Vector2(5.2, 4.1)]), 28, hue.lightened(0.55), Color("fffbe0"))
	var ring: MeshInstance3D = MeshUtils.add_mesh_instance(root, halo.to_mesh(), CreatureMeshes.glow_material(), "Halo")
	ring.visible = false
	_caps.append(root)
	_halos.append(ring)
	_cap_glow.append(0.0)


# --- Rolling ---------------------------------------------------------------

func _tick_ball(index: int, at: Vector3, delta: float) -> void:
	var ball: Node3D = _balls[index]
	var pos: Vector3 = ball.position
	var speed: Vector3 = _ball_velocity[index]
	var slope: Vector3 = Critter.ground_normal(_world.sample_height, pos)
	var downhill: Vector3 = Vector3(slope.x, 0.0, slope.z)
	if speed.length() > 0.8 or downhill.length() > 0.16:
		speed += downhill * 34.0 * delta
	speed *= exp(-0.9 * delta)
	var away: Vector3 = (pos - at) * Vector3(1.0, 0.0, 1.0)
	var room: float = BALL_RADIUS + 1.7
	if away.length() < room and absf(at.y - pos.y) < 4.4 and _player.move_state == BugController.MoveState.SURFACE:
		var push: Vector3 = away.normalized() if away.length() > 0.05 else _player.current_fwd
		var drive: float = maxf(_player.velocity.dot(push), 0.0) * 1.12
		speed += push * maxf(drive - speed.dot(push), 0.0)
		pos += push * (room - away.length())
	if speed.length() < 0.12:
		speed = Vector3.ZERO
	pos += speed * delta
	pos.y = _world.sample_height(pos.x, pos.z) + BALL_RADIUS
	var axis: Vector3 = Vector3.UP.cross(speed)
	if axis.length() > 0.05:
		ball.basis = (Basis(axis.normalized(), speed.length() * delta / BALL_RADIUS) * ball.basis).orthonormalized()
	ball.position = pos
	_ball_velocity[index] = speed
	var home: Vector2 = LawnLayout.BALLS[index]
	if Vector2(pos.x, pos.z).distance_to(home) > 70.0 or maxf(absf(pos.x), absf(pos.z)) > LandmarkData.WORLD_HALF - 8.0:
		ball.position = _at(home, BALL_RADIUS)
		_ball_velocity[index] = Vector3.ZERO
	elif Vector2(pos.x, pos.z).distance_to(LawnLayout.BASKET) < BASKET_RADIUS:
		_rest_in_basket(index)
		ProceduralAudio.play_sfx("bounce", 0.8, -6.0)
		berry_home.emit(index)


func _rest_in_basket(index: int) -> void:
	_ball_done[index] = true
	_ball_velocity[index] = Vector3.ZERO
	var turn: float = TAU * float(index) / 3.0
	_balls[index].position = _at(LawnLayout.BASKET, BALL_RADIUS * 0.9) + Vector3(cos(turn), 0.0, sin(turn)) * 3.5


func _build_ball(index: int) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(soup, Vector3.ZERO, Vector3.ONE * BALL_RADIUS, Color("5367a8"), 20, 12, Color("38467f"))
	for i: int in 6:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 6.0)
		CreatureMeshes.ball(soup, out * 0.95 + Vector3.UP * 3.0, Vector3(0.34, 0.42, 0.34), Color("2c3766"), 6, 4)
	CreatureMeshes.ball(soup, Vector3(2.0, 1.2, 1.9), Vector3.ONE * 0.75, Color("8fa0d4"), 8, 5, Color("8fa0d4"))
	var root: Node3D = Node3D.new()
	root.name = "Blueberry%d" % index
	root.position = _at(LawnLayout.BALLS[index], BALL_RADIUS)
	add_child(root)
	MeshUtils.add_mesh_instance(root, soup.to_mesh(), CreatureMeshes.body_material(), "Berry")
	_balls.append(root)
	_ball_velocity.append(Vector3.ZERO)
	_ball_done.append(false)


func _build_basket() -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 20:
		var turn: float = TAU * float(i) / 20.0
		var spot: Vector3 = _at(LawnLayout.BASKET + Vector2(cos(turn), sin(turn)) * 7.6, 0.2)
		MeshUtils.add_rock(soup, spot, Vector3(1.5, 0.75, 1.3), 560 + i, Color("a07a4c") if i % 2 == 0 else Color("7a5634"), 8, 5)
	MeshUtils.add_mesh_instance(self, soup.to_mesh(), CreatureMeshes.body_material(), "AcornCupRim")
	var disc: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 24:
		var a: Vector2 = LawnLayout.BASKET + Vector2.from_angle(TAU * float(i) / 24.0) * 6.9
		var b: Vector2 = LawnLayout.BASKET + Vector2.from_angle(TAU * float(i + 1) / 24.0) * 6.9
		disc.tri(_at(LawnLayout.BASKET, 0.14), _at(a, 0.14), _at(b, 0.14), Color("d9b06a"))
	MeshUtils.add_mesh_instance(self, disc.to_mesh(), CreatureMeshes.body_material(), "AcornCup")


# --- Meshes ----------------------------------------------------------------

func _pickup(at: Vector3, mesh: ArrayMesh) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = at
	add_child(root)
	var item: MeshInstance3D = MeshUtils.add_mesh_instance(root, mesh, CreatureMeshes.body_material(), "Item")
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ring(halo, Vector3.ZERO, 2.2, 0.09, Color("ffe9a0"))
	var ring: MeshInstance3D = MeshUtils.add_mesh_instance(root, halo.to_mesh(), CreatureMeshes.glow_material(), "Halo")
	for part: MeshInstance3D in [item, ring]:
		part.visibility_range_end = 150.0
	return root


static func _crate_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_box(soup, Transform3D.IDENTITY, Vector3(2.2, 1.8, 2.2), Color("a9804e"))
	for y: float in [-0.7, 0.7]:
		MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), Vector3(2.4, 0.3, 2.4), Color("6d4e30"))
	return soup.to_mesh()


static func _flag_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -2.2, 0.0), Vector3(0.0, 3.4, 0.0)]), PackedFloat32Array([0.14, 0.1]), 6, Color("6d5139"), Color("a5825a"))
	soup.tri(Vector3(0.0, 3.3, 0.0), Vector3(2.8, 2.4, 0.0), Vector3(0.0, 1.5, 0.0), Color("e0412f"))
	return soup.to_mesh()


static func _snack_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.0, -1.7), Vector2(0.7, -1.2), Vector2(1.25, -0.2), Vector2(1.2, 0.5), Vector2(0.7, 0.95), Vector2(0.0, 1.05)]), 12, Color("c0262c"), Color("e8484a"))
	for i: int in 5:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 5.0)
		MeshUtils.add_leaf(soup, Vector3.UP, out * 1.2 + Vector3.UP * 0.95, Vector3.UP, 0.32, 0.15, Color("5d8f3c"), Color("86b552"), 3)
	return soup.to_mesh()


func _at(spot: Vector2, lift: float) -> Vector3:
	return Vector3(spot.x, _world.sample_height(spot.x, spot.y) + lift, spot.y)
