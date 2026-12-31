class_name RoamingEvents
extends Node3D
## Things that simply happen while you walk: a star comes down, seeds drift
## out of the sky, a fly runs off with a gem, a golden snail goes by. One at a
## time, near the beetle, with a clock.

signal announced(title: String, text: String)
signal rewarded(title: String, ink: int)
signal faded(title: String, text: String)
signal seed_caught

const KINDS: Array[String] = ["star", "seedfall", "thief", "snail"]
const TITLES: Dictionary[String, String] = {"star": "A falling star", "seedfall": "Seed fall", "thief": "Stop, thief!", "snail": "The golden snail"}
const TEXTS: Dictionary[String, String] = {
	"star": "It came down over there. Reach it before it cools",
	"seedfall": "Catch the glowing seeds as they drift down",
	"thief": "That fly has a gem. Catch it when it lands",
	"snail": "Creep up to it. It hates running feet",
}
const SECONDS: Dictionary[String, float] = {"star": 75.0, "seedfall": 40.0, "thief": 60.0, "snail": 70.0}
const FIRST_WAIT: float = 50.0
const WAIT: Vector2 = Vector2(75.0, 140.0)
const SEEDS: int = 10
const REACH: float = 5.5
const SNEAK_SPEED: float = 13.0

var enabled: bool = true
## Which event is running, or "".
var current: String = ""
var time_left: float = 0.0

var _world: DioramaBuilder
var _player: BugController
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wait: float = FIRST_WAIT
var _last: String = ""
var _root: Node3D
var _spot: Vector3 = Vector3.ZERO
var _seeds: Array[Node3D] = []
var _caught: int = 0
var _time: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _rest: float = 0.0
var _fall: float = 0.0
var _spooked: float = 0.0


func setup(world: DioramaBuilder) -> void:
	_world = world
	_player = world.player
	_rng.seed = 4711


## Where the action is, or Vector3.INF.
func get_spot() -> Vector3:
	if current.is_empty():
		return Vector3.INF
	if current == "seedfall":
		var best: Vector3 = Vector3.INF
		for item: Node3D in _seeds:
			if item.visible and _player.global_position.distance_squared_to(item.position) < _player.global_position.distance_squared_to(best):
				best = item.position
		return best
	return _spot + Vector3.UP * 4.0


func get_actor() -> Node3D:
	return _root


func get_seeds() -> Array[Node3D]:
	return _seeds


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	if current.is_empty():
		if not enabled:
			return
		_wait -= delta
		if _wait <= 0.0:
			start(_choose())
		return
	time_left -= delta
	if not enabled or time_left <= 0.0:
		if current == "seedfall" and _caught > 0:
			_finish(_caught * 3)
		else:
			_give_up("Gone. There will be another")
		return
	match current:
		"star":
			_tick_star(delta)
		"seedfall":
			_tick_seeds(delta)
		"thief":
			_tick_thief(delta)
		"snail":
			_tick_snail(delta)


func _choose() -> String:
	var kinds: Array[String] = KINDS.duplicate()
	kinds.erase(_last)
	return kinds[_rng.randi() % kinds.size()]


## Begins an event near the beetle.
func start(kind: String) -> void:
	stop()
	current = kind
	_last = kind
	time_left = SECONDS[kind]
	_caught = 0
	_spooked = 0.0
	_root = Node3D.new()
	_root.name = "Event"
	add_child(_root)
	_spot = _open_spot({"star": Vector2(85.0, 130.0), "seedfall": Vector2(26.0, 40.0), "thief": Vector2(28.0, 44.0), "snail": Vector2(40.0, 60.0)}[kind])
	match kind:
		"star":
			_build_star()
		"seedfall":
			_build_seeds()
		"thief":
			CreatureMeshes.build("fly", _root)
			var gem: MeshUtils.Soup = MeshUtils.Soup.new()
			CreatureMeshes.ball(gem, Vector3(0.0, -0.3, -0.6), Vector3(0.9, 1.2, 0.9), Color("ff7ab0"), 6, 3, Color("c03a80"))
			MeshUtils.add_mesh_instance(_root, gem.to_mesh(), CreatureMeshes.glow_material(), "Gem")
			_root.position = _spot + Vector3.UP * 6.0
			_goal = _root.position
			_rest = 0.0
		"snail":
			CreatureMeshes.build("goldsnail", _root)
			_root.position = _spot
			_root.rotation.y = _rng.randf() * TAU
	announced.emit(TITLES[kind], TEXTS[kind])


func stop() -> void:
	current = ""
	_seeds.clear()
	_wait = _rng.randf_range(WAIT.x, WAIT.y)
	if _root != null:
		_root.queue_free()
		_root = null


func _finish(ink: int) -> void:
	var title: String = TITLES[current]
	stop()
	rewarded.emit(title, ink)


func _give_up(text: String) -> void:
	var title: String = TITLES[current]
	stop()
	faded.emit(title, text)


# A place on open ground at some distance from the beetle.
func _open_spot(reach: Vector2) -> Vector3:
	var at: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
	var spot: Vector2 = at
	for i: int in 24:
		spot = at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(reach.x, reach.y)
		if _world.open_world_ground(spot):
			break
	spot = spot.clamp(Vector2.ONE * -(LandmarkData.WORLD_HALF - 24.0), Vector2.ONE * (LandmarkData.WORLD_HALF - 24.0))
	return Vector3(spot.x, _world.sample_height(spot.x, spot.y), spot.y)


# --- A falling star --------------------------------------------------------

func _build_star() -> void:
	_fall = 1.0
	var star: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 10:
		var y: float = 1.0 - 2.0 * (float(i) + 0.5) / 10.0
		var out: Vector3 = Vector3(cos(float(i) * 2.399) * sqrt(1.0 - y * y), y, sin(float(i) * 2.399) * sqrt(1.0 - y * y))
		MeshUtils.add_tube(star, PackedVector3Array([out * 0.4, out * 3.1]), PackedFloat32Array([0.9, 0.05]), 5, Color("fff8d8"), Color("ffd257"))
	MeshUtils.add_mesh_instance(_root, star.to_mesh(), CreatureMeshes.glow_material(), "Star").position.y = 2.6
	var beam: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(beam, PackedVector2Array([Vector2(1.6, 0.0), Vector2(0.4, 150.0)]), 12, Color(1.0, 0.92, 0.6, 0.5), Color(1.0, 0.92, 0.6, 0.0))
	var haze: StandardMaterial3D = MeshUtils.vertex_color_material(1.0, 0.0, true)
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.disable_fog = true
	MeshUtils.add_mesh_instance(_root, beam.to_mesh(), haze, "Beam")
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color("ffe39a")
	light.omni_range = 34.0
	light.light_energy = 2.4
	light.position.y = 5.0
	_root.add_child(light)
	_root.position = _spot + Vector3(60.0, 160.0, 40.0)


func _tick_star(delta: float) -> void:
	if _fall > 0.0:
		_fall = maxf(_fall - delta / 1.4, 0.0)
		_root.position = _spot + Vector3(60.0, 160.0, 40.0) * _fall
		if _fall <= 0.0:
			ProceduralAudio.play_sfx("thud", 0.7, -6.0)
	(_root.get_node(^"Star") as Node3D).rotation.y = _time
	if _player.global_position.distance_to(_spot) < REACH + 1.5:
		_finish(35)


# --- Seed fall -------------------------------------------------------------

func _build_seeds() -> void:
	for i: int in SEEDS:
		var item: Node3D = LawnItems._thistledown()
		item.top_level = true
		var out: Vector2 = Vector2.from_angle(float(i) * 2.399) * (5.0 + 5.2 * sqrt(float(i)))
		var spot: Vector2 = Vector2(_spot.x, _spot.z) + out
		item.position = Vector3(spot.x, _world.sample_height(spot.x, spot.y) + 24.0 + 7.0 * float(i), spot.y)
		_root.add_child(item)
		_seeds.append(item)


func _tick_seeds(delta: float) -> void:
	var left: int = 0
	for i: int in _seeds.size():
		var item: Node3D = _seeds[i]
		if not item.visible:
			continue
		left += 1
		var floor_here: float = _world.sample_height(item.position.x, item.position.z) + 1.6
		if item.position.y > floor_here:
			item.position += Vector3(sin(_time * 1.4 + float(i)) * 2.4, -5.2, cos(_time * 1.1 + float(i)) * 2.4) * delta
		item.rotation.y = _time + float(i)
		if _player.global_position.distance_to(item.position) < REACH:
			item.visible = false
			left -= 1
			_caught += 1
			seed_caught.emit()
	if left == 0:
		_finish(_caught * 3 + 10)


# --- The gem thief ---------------------------------------------------------

func _tick_thief(delta: float) -> void:
	var at: Vector3 = _root.position
	_spot = Vector3(at.x, _world.sample_height(at.x, at.z), at.z)
	var gap: float = _player.global_position.distance_to(at)
	if gap < REACH:
		_finish(30)
		return
	_rest -= delta
	var flying: bool = _rest <= 0.0
	if flying:
		var to: Vector3 = (_goal - at) * Vector3(1.0, 0.0, 1.0)
		if to.length() < 1.5:
			_rest = 3.4
			var next: Vector3 = _open_spot(Vector2(20.0, 38.0))
			_goal = next
			return
		var step: Vector3 = to.normalized() * minf(26.0 * delta, to.length())
		_root.position += step
		_root.position.y = lerpf(at.y, _spot.y + 7.0 + 2.0 * sin(_time * 5.0), MathNoise.damp(4.0, delta))
		_root.basis = Basis.looking_at(to.normalized(), Vector3.UP)
	else:
		_root.position.y = lerpf(at.y, _spot.y + 0.4, MathNoise.damp(5.0, delta))
	for side: float in [-1.0, 1.0]:
		var wing: Node3D = _root.get_node_or_null(^"WingR" if side > 0.0 else ^"WingL") as Node3D
		if wing != null:
			wing.rotation.z = side * (sin(_time * 50.0) * 0.8 if flying else 0.1)


# --- The golden snail ------------------------------------------------------

func _tick_snail(delta: float) -> void:
	var gap: float = _player.global_position.distance_to(_root.position)
	var fast: bool = _player.velocity.length() > SNEAK_SPEED and not _player.quiet
	_spooked = maxf(_spooked + (delta * 2.2 if gap < 26.0 and fast else -delta * 0.4), 0.0)
	_root.scale = Vector3.ONE * (1.0 - 0.3 * clampf(_spooked, 0.0, 1.0))
	if _spooked >= 1.0:
		_give_up("It heard you, and it was not there any more")
		return
	var step: Vector3 = -_root.basis.z.normalized() * 1.1 * delta
	var next: Vector3 = _root.position + step
	_root.position = Vector3(next.x, _world.sample_height(next.x, next.z), next.z)
	_spot = _root.position
	if gap < REACH + 1.5:
		_finish(45)
