class_name NoticeBoard
extends Node3D
## The board at camp: three small jobs a day, each counted from how far a stat
## has moved since it was pinned up. Around it the camp grows with every few
## favours done.

signal job_done(job: Dictionary)

const GROWTH: Array[int] = [2, 4, 6, 8, 11, 14]
const GROWTH_NAMES: Array[String] = ["Bunting", "An ember pot", "A map stand", "A string of lamps", "A flower arch", "A statue. Of you"]

var _height_fn: Callable
var _game: Dictionary = {}
var _stat: Callable
var _stage: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## `stat_fn` is Callable(id: String) -> float.
func setup(height_fn: Callable, game: Dictionary, stat_fn: Callable) -> void:
	_height_fn = height_fn
	_game = game
	_stat = stat_fn
	_rng.randomize()
	_build_board()
	if (_game["board"] as Array).is_empty():
		pin_new_jobs(false)


func get_spot() -> Vector3:
	return _at(LawnLayout.NOTICE_BOARD, 0.0)


func pin_new_jobs(peaceful: bool) -> void:
	var pool: Array[Dictionary] = []
	for job: Dictionary in BoardData.JOBS:
		if not (peaceful and job["id"] == "fool"):
			pool.append(job)
	var board: Array = []
	for i: int in BoardData.SLOTS:
		var pick: int = _rng.randi_range(0, pool.size() - 1)
		board.append({"id": pool[pick]["id"], "from": float(_stat.call(pool[pick]["stat"])), "done": false})
		pool.remove_at(pick)
	_game["board"] = board
	SaveManager.touch()


## {"job": Dictionary, "count": float, "done": bool} for each pinned job.
func get_jobs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Variant in _game["board"] as Array:
		if not entry is Dictionary:
			continue
		var job: Dictionary = BoardData.get_job(str((entry as Dictionary).get("id", "")))
		if job.is_empty():
			continue
		var moved: float = float(_stat.call(job["stat"])) - float((entry as Dictionary).get("from", 0.0))
		out.append({"job": job, "count": clampf(moved, 0.0, float(job["count"])), "done": bool((entry as Dictionary).get("done", false))})
	return out


func check() -> void:
	for entry: Variant in _game["board"] as Array:
		if not entry is Dictionary or bool((entry as Dictionary).get("done", false)):
			continue
		var job: Dictionary = BoardData.get_job(str((entry as Dictionary).get("id", "")))
		if job.is_empty() or float(_stat.call(job["stat"])) - float((entry as Dictionary).get("from", 0.0)) < float(job["count"]):
			continue
		(entry as Dictionary)["done"] = true
		SaveManager.touch()
		job_done.emit(job)


## Builds what the camp has earned. Returns the names of new pieces.
func grow(favours: int) -> PackedStringArray:
	var added: PackedStringArray = PackedStringArray()
	while _stage < GROWTH.size() and favours >= GROWTH[_stage]:
		_build_stage(_stage)
		added.append(GROWTH_NAMES[_stage])
		_stage += 1
	return added


func get_stage() -> int:
	return _stage


func _at(spot: Vector2, lift: float) -> Vector3:
	return Vector3(spot.x, float(_height_fn.call(spot.x, spot.y)) + lift, spot.y)


func _solid(soup: MeshUtils.Soup, node_name: String, surface: int = GameConfig.SurfaceType.DRY_WOOD) -> void:
	MeshUtils.add_solid(self, soup.to_mesh(), CreatureMeshes.body_material(), node_name, surface)


func _build_board() -> void:
	var foot: Vector3 = get_spot()
	var facing: Basis = Basis(Vector3.UP, -0.75)
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	for side: float in [-1.0, 1.0]:
		var post: Vector3 = facing * Vector3(3.0 * side, 0.0, 0.0)
		MeshUtils.add_tube(soup, PackedVector3Array([foot + post + Vector3.DOWN, foot + post + Vector3.UP * 7.4]), PackedFloat32Array([0.36, 0.28]), 7, Color("5b4330"), Color("7d5f42"))
	MeshUtils.add_box(soup, Transform3D(facing, foot + Vector3.UP * 4.7), Vector3(6.8, 4.2, 0.4), Color("a5825a"))
	MeshUtils.add_box(soup, Transform3D(facing * Basis(Vector3.RIGHT, 0.3), foot + Vector3.UP * 7.2 + facing * Vector3(0.0, 0.0, 0.3)), Vector3(8.0, 0.3, 2.0), Color("6d5139"))
	for i: int in 3:
		var note: Vector3 = Vector3(-2.0 + 2.0 * float(i), 4.7 + 0.35 * float(i % 2), 0.26)
		MeshUtils.add_box(soup, Transform3D(facing * Basis(Vector3.BACK, 0.12 * (float(i) - 1.0)), foot + facing * note), Vector3(1.6, 2.1, 0.08), UiKit.PAPER)
		CreatureMeshes.ball(soup, foot + facing * (note + Vector3(0.0, 0.85, 0.08)), Vector3.ONE * 0.16, Color("c0392b"), 6, 4, Color("c0392b"))
	_solid(soup, "Board")


func _build_stage(stage: int) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	match stage:
		0:
			var a: Vector3 = _at(Vector2(-3.0, -13.0), 8.6)
			var b: Vector3 = _at(Vector2(12.0, -16.5), 9.2)
			for foot: Vector3 in [a, b]:
				MeshUtils.add_tube(soup, PackedVector3Array([foot + Vector3.DOWN * 10.0, foot]), PackedFloat32Array([0.3, 0.2]), 6, Color("5b4330"), Color("8a6a49"))
			for i: int in 9:
				var u: float = (float(i) + 0.5) / 9.0
				var at: Vector3 = a.lerp(b, u) + Vector3.DOWN * 2.0 * sin(u * PI)
				var along: Vector3 = (b - a).normalized() * 0.75
				var hue: Color = [Color("e0663a"), Color("f0b830"), Color("5fae7a"), Color("6f8fd0")][i % 4]
				soup.tri(at - along, at + along, at + Vector3.DOWN * 1.9, hue)
				soup.tri(at + along, at - along, at + Vector3.DOWN * 1.9, hue)
		1:
			var foot: Vector3 = _at(Vector2(6.0, -1.0), 0.0)
			for i: int in 8:
				var turn: float = TAU * float(i) / 8.0
				MeshUtils.add_rock(soup, foot + Vector3(cos(turn) * 1.7, 0.2, sin(turn) * 1.7), Vector3(0.7, 0.5, 0.6), 600 + i, Color("8f897c"), 7, 4)
			for i: int in 3:
				var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, 2.1 * float(i))
				MeshUtils.add_tube(soup, PackedVector3Array([foot + out * 1.1 + Vector3.UP * 0.2, foot - out * 0.3 + Vector3.UP * 1.3]), PackedFloat32Array([0.18, 0.12]), 5, Color("3a2a1e"), Color("6d4630"))
			var fire: MeshUtils.Soup = MeshUtils.Soup.new()
			CreatureMeshes.ball(fire, foot + Vector3.UP * 0.7, Vector3(0.65, 0.95, 0.65), Color("ffd060"), 9, 6, Color("ff7a2a"))
			MeshUtils.add_mesh_instance(self, fire.to_mesh(), CreatureMeshes.glow_material(), "Ember")
			_add_lamp(foot + Vector3.UP * 2.4, Color("ffb060"), 13.0)
		2:
			var foot: Vector3 = _at(Vector2(15.5, 0.5), 0.0)
			for side: float in [-1.0, 1.0]:
				MeshUtils.add_tube(soup, PackedVector3Array([foot + Vector3(side * 1.6, -0.5, 0.8), foot + Vector3(side * 0.3, 5.6, -0.4)]), PackedFloat32Array([0.2, 0.16]), 6, Color("5b4330"), Color("8a6a49"))
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.RIGHT, -0.22), foot + Vector3(0.0, 3.7, 0.35)), Vector3(4.2, 3.2, 0.2), UiKit.PAPER)
			for i: int in 5:
				MeshUtils.add_box(soup, Transform3D(Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.BACK, 0.5 * float(i)), foot + Vector3(-1.2 + 0.6 * float(i), 3.5 + 0.3 * float(i % 3), 0.5)), Vector3(0.9, 0.1, 0.06), UiKit.INK_SOFT)
		3:
			var a: Vector3 = _at(Vector2(17.0, -7.0), 7.4)
			var b: Vector3 = _at(Vector2(19.0, 4.0), 7.8)
			var lamps: MeshUtils.Soup = MeshUtils.Soup.new()
			for foot: Vector3 in [a, b]:
				MeshUtils.add_tube(soup, PackedVector3Array([foot + Vector3.DOWN * 9.0, foot]), PackedFloat32Array([0.28, 0.2]), 6, Color("5b4330"), Color("8a6a49"))
			for i: int in 5:
				var u: float = (float(i) + 0.5) / 5.0
				CreatureMeshes.ball(lamps, a.lerp(b, u) + Vector3.DOWN * (0.6 + 1.6 * sin(u * PI)), Vector3(0.45, 0.6, 0.45), Color("ffe9a0"), 8, 5, Color("ffc060"))
			MeshUtils.add_mesh_instance(self, lamps.to_mesh(), CreatureMeshes.glow_material(), "Lamps")
			_add_lamp(a.lerp(b, 0.5), Color("ffdf9a"), 16.0)
		4:
			var foot: Vector3 = _at(Vector2(-4.5, -4.0), 0.0)
			var arch: PackedVector3Array = PackedVector3Array()
			var width: PackedFloat32Array = PackedFloat32Array()
			for i: int in 13:
				var turn: float = PI * float(i) / 12.0
				arch.append(foot + Vector3(0.4 * cos(turn), sin(turn) * 7.5 - 0.6, cos(turn) * 4.2))
				width.append(0.3)
			MeshUtils.add_tube(soup, arch, width, 6, Color("5f7d3c"), Color("7f9a4c"))
			for i: int in 11:
				CreatureMeshes.ball(soup, arch[i + 1] + Vector3(0.35 * (float(i % 2) * 2.0 - 1.0), 0.2, 0.0), Vector3.ONE * 0.62, [Color("f7c6d6"), Color("fff3dc"), Color("f2b134")][i % 3], 8, 5)
		5:
			var foot: Vector3 = _at(Vector2(21.0, -12.0), 0.0)
			var gold: Color = Color("d9a83a")
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(3.0, -0.6), Vector2(2.8, 0.8), Vector2(2.3, 1.0), Vector2(2.1, 3.0), Vector2(2.6, 3.4), Vector2(0.0, 3.5)]), 16, Color("8f897c"), Color("c9c2b2"), foot)
			CreatureMeshes.ball(soup, foot + Vector3(0.0, 4.7, 0.6), Vector3(1.3, 1.1, 1.8), gold, 14, 8)
			CreatureMeshes.ball(soup, foot + Vector3(0.0, 4.6, -1.2), Vector3(0.9, 0.7, 0.7), gold.lightened(0.1), 12, 7)
			CreatureMeshes.ball(soup, foot + Vector3(0.0, 4.5, -2.0), Vector3(0.55, 0.45, 0.5), gold, 10, 6)
			MeshUtils.add_tube(soup, PackedVector3Array([foot + Vector3(0.7, 4.0, -1.6), foot + Vector3(1.6, 6.4, -2.6)]), PackedFloat32Array([0.14, 0.05]), 6, gold, UiKit.CREAM)
	_solid(soup, "Camp%d" % stage)


func _add_lamp(at: Vector3, color: Color, reach: float) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = 1.1
	lamp.position = at
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.distance_fade_length = 20.0
	add_child(lamp)
