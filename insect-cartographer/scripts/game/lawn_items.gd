class_name LawnItems
extends Node3D
## Loose objects the beetle can touch: pigment beads, bounce flowers, warm
## updrafts, thistledown, and the quest things (seeds, letters, lanterns,
## larvae). Everything is found by distance, so nothing here needs a trigger.

signal collected(kind: String, index: int, at: Vector3)
signal bounced
signal pollinated(index: int)
signal lantern_lit(index: int)
signal larva_home

const INNER_BEADS: int = 116
const BEADS: int = 292
const BEAD_NEAR: float = 130.0
## Things further away than this are left as they are.
const WAKE: float = 95.0
const BOUNCE_SPEED: float = 118.0
const UPDRAFT_RADIUS: float = 7.5
const UPDRAFT_HEIGHT: float = 62.0
const UPDRAFT_SPEED: float = 26.0
const FLOAT_SECONDS: float = 6.5
const GLOW_SECONDS: float = 45.0
const TRAIL_STEP: float = 0.8
const LARVA_GAP: int = 6
const SPECKS_PER_COLUMN: int = 26

## Millimetres from which beads are picked up. A charm widens it.
var bead_reach: float = 3.0
## Index of the flower whose pollen the beetle carries, or -1.
var pollen: int = -1
var pollen_active: bool = false
var glow: float = 0.0
var following: int = 0

var _world: WorldRoot
var _player: BugController
var _bead_home: PackedVector3Array = PackedVector3Array()
var _bead_live: PackedByteArray = PackedByteArray()
# Beads worth checking each step, sorted out again every 20 mm.
var _bead_close: PackedInt32Array = PackedInt32Array()
var _bead_sorted_at: Vector3 = Vector3.INF
var _beads: MultiMeshInstance3D
var _flowers: Array[Node3D] = []
var _bloomed: Array[bool] = []
var _flower_squash: Array[float] = []
var _bounce_lock: float = 0.0
var _down: Array[Node3D] = []
var _down_wait: Array[float] = []
var _parachute: Node3D
var _columns: Array[MultiMeshInstance3D] = []
var _seeds: Array[Node3D] = []
var _letters: Array[Node3D] = []
var _lanterns: Array[Node3D] = []
var _lit: Array[bool] = []
var _larvae: Array[Node3D] = []
var _larva_state: Array[int] = []
var _larva_home: Vector3 = Vector3.ZERO
var _trail: PackedVector3Array = PackedVector3Array()
var _trail_up: PackedVector3Array = PackedVector3Array()
var _dust: MeshInstance3D
var _glow_light: OmniLight3D
var _time: float = 0.0


func setup(world: WorldRoot, clearings: Array[Vector3]) -> void:
	_world = world
	_player = world.player
	_build_beads(clearings)
	for i: int in LawnLayout.FLOWERS.size():
		_build_flower(i)
	_build_columns()
	for spot: Vector2 in LawnLayout.THISTLEDOWN:
		var puff: Node3D = _thistledown()
		puff.position = _at(spot, 1.0)
		add_child(puff)
		_down.append(puff)
		_down_wait.append(0.0)
	_parachute = _thistledown()
	_parachute.visible = false
	add_child(_parachute)
	for spot: Vector2 in LawnLayout.SEEDS:
		_seeds.append(_pickup(_at(spot, 1.6), _seed_mesh()))
	for id: String in LawnLayout.LETTER_PLACES:
		_letters.append(_pickup((world as DioramaBuilder).props.beacon_points[id] + Vector3(3.6, 0.0, 0.0), _letter_mesh()))
	for i: int in LawnLayout.LANTERNS.size():
		_build_lantern(i)
	for spot: Vector2 in LawnLayout.LARVAE:
		var larva: Node3D = Node3D.new()
		larva.position = _at(spot, 0.0)
		larva.visible = false
		add_child(larva)
		CreatureMeshes.build("larva", larva)
		_larvae.append(larva)
		_larva_state.append(-1)
	_dust = MeshInstance3D.new()
	var speck: SphereMesh = SphereMesh.new()
	speck.radius = 0.45
	speck.height = 0.9
	_dust.mesh = speck
	_dust.material_override = _bright(Color("ffd84a"))
	_dust.visible = false
	add_child(_dust)
	_glow_light = OmniLight3D.new()
	_glow_light.light_color = Color("e4ff8a")
	_glow_light.omni_range = 20.0
	_glow_light.visible = false
	add_child(_glow_light)


## Shows what the quests still need. Called when progress loads or changes.
func sync(quests: Dictionary, flags: Array) -> void:
	var seeds_on: bool = quests.get("seeds", 0) == 1
	for i: int in _seeds.size():
		_seeds[i].visible = seeds_on and not flags.has("seed_%d" % i)
	var letters_on: bool = quests.get("letters", 0) == 1
	for i: int in _letters.size():
		_letters[i].visible = letters_on and not flags.has("letter_%d" % i)
	for i: int in _lanterns.size():
		_set_lit(i, quests.get("lanterns", 0) >= 2 or flags.has("lantern_%d" % i))
	pollen_active = quests.get("pollen", 0) == 1
	if not pollen_active:
		pollen = -1
	for i: int in _flowers.size():
		_set_bloomed(i, quests.get("pollen", 0) >= 2 or flags.has("bloom_%d" % i))
	var state: int = quests.get("larvae", 0)
	for i: int in _larvae.size():
		var home: bool = state >= 2 or flags.has("larva_%d" % i)
		if home:
			_larva_state[i] = 2
			_larvae[i].position = _larva_home + Vector3(2.6 * float(i) - 4.0, 0.0, 5.0)
			_larvae[i].position.y = _world.sample_height(_larvae[i].position.x, _larvae[i].position.z)
		elif state == 1:
			_larva_state[i] = maxi(_larva_state[i], 0)
		else:
			_larva_state[i] = -1
		_larvae[i].visible = _larva_state[i] >= 0


func set_larva_home(at: Vector3) -> void:
	_larva_home = at


func give_glow() -> void:
	glow = GLOW_SECONDS


func respawn_beads() -> void:
	for i: int in BEADS:
		_bead_live[i] = 1
		if _beads != null:
			_pose_bead(i)


## Drops carried things, after a faint.
func drop_all() -> void:
	glow = 0.0
	pollen = -1
	for i: int in _larvae.size():
		if _larva_state[i] == 1:
			_larva_state[i] = 0
			_larvae[i].position = _at(LawnLayout.LARVAE[i], 0.0)
	following = 0


## Nearest open quest thing of a kind, or Vector3.INF.
func nearest(kind: String, from: Vector3) -> Vector3:
	var spots: PackedVector3Array = PackedVector3Array()
	match kind:
		"seed":
			for item: Node3D in _seeds:
				if item.visible:
					spots.append(item.position)
		"letter":
			for item: Node3D in _letters:
				if item.visible:
					spots.append(item.position)
		"lantern":
			for i: int in _lanterns.size():
				if not _lit[i]:
					spots.append(_lanterns[i].position + Vector3.UP * 6.0)
		"larva":
			for i: int in _larvae.size():
				if _larva_state[i] == 0:
					spots.append(_larvae[i].position)
			if spots.is_empty() and following > 0:
				spots.append(_larva_home)
		"pollinate":
			for i: int in _flowers.size():
				if not _bloomed[i] and i != pollen:
					spots.append(_flowers[i].position + Vector3.UP * 4.0)
	var best: Vector3 = Vector3.INF
	for spot: Vector3 in spots:
		if from.distance_squared_to(spot) < from.distance_squared_to(best):
			best = spot
	return best


func get_flower_top(index: int) -> Vector3:
	return _flowers[index].position + Vector3.UP * 3.6


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	_bounce_lock = maxf(_bounce_lock - delta, 0.0)
	var at: Vector3 = _player.global_position
	_tick_beads(at)
	_tick_flowers(at, delta)
	_tick_air(at, delta)
	_tick_quest_items(at)
	_tick_lanterns(at, delta)
	_tick_larvae(at, delta)
	_dust.visible = pollen >= 0
	if pollen >= 0:
		_dust.global_position = at + _player.current_up * 2.3 + Vector3.UP * 0.2 * sin(_time * 4.0)


# --- Beads -----------------------------------------------------------------

func _tick_beads(at: Vector3) -> void:
	if at.distance_squared_to(_bead_sorted_at) > 400.0:
		_bead_sorted_at = at
		_bead_close.clear()
		for i: int in BEADS:
			if at.distance_squared_to(_bead_home[i]) < BEAD_NEAR * BEAD_NEAR:
				_bead_close.append(i)
	for i: int in _bead_close:
		if _bead_live[i] == 0:
			continue
		var home: Vector3 = _bead_home[i]
		var gap: float = at.distance_squared_to(home)
		if gap > WAKE * WAKE:
			continue
		if gap < bead_reach * bead_reach:
			_bead_live[i] = 0
			collected.emit("bead", i, home)
		_pose_bead(i)


func _pose_bead(i: int) -> void:
	var home: Vector3 = _bead_home[i]
	var live: bool = _bead_live[i] == 1
	var size: float = 1.0 if live else 0.0001
	_beads.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _time * 2.0 + float(i)).scaled(Vector3.ONE * size), home + Vector3.UP * 0.25 * sin(_time * 2.4 + float(i))))


func _build_beads(clearings: Array[Vector3]) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 88
	var count: int = 0
	while count < BEADS:
		# Short arcs of four, so one bead leads to the next.
		var spot: Vector2 = PropsBuilder._free_spot(rng, 205.0 if count < INNER_BEADS else LandmarkData.WORLD_HALF - 40.0, clearings, 0.0 if count < INNER_BEADS else 215.0)
		var heading: float = rng.randf() * TAU
		for i: int in 4:
			_bead_home.append(_at(spot, 1.7))
			heading += rng.randf_range(-0.5, 0.5)
			spot += Vector2.from_angle(heading) * 4.6
			count += 1
	_bead_live.resize(BEADS)
	respawn_beads()
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var gem: SphereMesh = SphereMesh.new()
	gem.radius = 0.62
	gem.height = 1.5
	gem.radial_segments = 6
	gem.rings = 3
	multi.mesh = gem
	multi.instance_count = BEADS
	var tints: Array[Color] = [Color("3a78d8"), Color("e05a3a"), Color("f0b830"), Color("8a4fd0"), Color("27a68a")]
	for i: int in BEADS:
		multi.set_instance_color(i, tints[(i / 4) % tints.size()])
	_beads = MultiMeshInstance3D.new()
	_beads.name = "PigmentBeads"
	_beads.multimesh = multi
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.15
	material.emission_enabled = true
	material.emission = Color(0.16, 0.14, 0.12)
	_beads.material_override = material
	add_child(_beads)
	respawn_beads()


# --- Bounce flowers --------------------------------------------------------

func _tick_flowers(at: Vector3, delta: float) -> void:
	for i: int in _flowers.size():
		if at.distance_squared_to(_flowers[i].position) > WAKE * WAKE:
			continue
		_flower_squash[i] = move_toward(_flower_squash[i], 0.0, delta * 2.2)
		var spring: float = 1.0 - 0.35 * _flower_squash[i] * cos(_flower_squash[i] * 14.0)
		_flowers[i].get_node(^"Petals").scale = Vector3(1.0, spring, 1.0) * (1.0 if _bloomed[i] else 0.86)
		var top: Vector3 = get_flower_top(i)
		if _bounce_lock > 0.0 or Vector2(at.x - top.x, at.z - top.z).length() > 3.5 or absf(at.y - top.y) > 1.8 or _player.velocity.y > 20.0:
			continue
		_bounce(i)


func _bounce(index: int) -> void:
	_bounce_lock = 0.35
	_flower_squash[index] = 1.0
	var flat: Vector3 = _player.velocity * Vector3(0.5, 0.0, 0.5)
	_player.launch(flat + Vector3.UP * BOUNCE_SPEED, 0.25)
	bounced.emit()
	if not pollen_active:
		return
	if pollen >= 0 and pollen != index and not _bloomed[index]:
		_set_bloomed(index, true)
		pollinated.emit(index)
	pollen = index


func _set_bloomed(index: int, on: bool) -> void:
	_bloomed[index] = on
	(_flowers[index].get_node(^"Halo") as Node3D).visible = on


func _build_flower(index: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "BounceFlower%d" % index
	root.position = _at(LawnLayout.FLOWERS[index], 0.0)
	add_child(root)
	var tint: Color = LawnLayout.FLOWER_TINTS[index]
	var stem: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(stem, PackedVector2Array([Vector2(2.2, -1.5), Vector2(1.4, 0.8), Vector2(2.4, 2.0), Vector2(4.0, 2.8), Vector2(3.6, 3.4), Vector2(0.0, 3.6)]), 18, Color("5a7f3a"), Color("e2a83a"))
	MeshUtils.add_solid(root, stem.to_mesh(), CreatureMeshes.body_material(), "Cushion", GameConfig.SurfaceType.DAMP_MOSS)
	var petals: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 13:
		var angle: float = TAU * float(i) / 13.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		MeshUtils.add_leaf(petals, out * 3.0 + Vector3.UP * (2.9 + 0.1 * float(i % 2)), out * 8.6 + Vector3.UP * (3.4 + 0.5 * float(i % 2)), Vector3.UP, 1.35, 0.7, tint.darkened(0.25), tint, 6)
	MeshUtils.add_mesh_instance(root, petals.to_mesh(), CreatureMeshes.body_material(), "Petals")
	var halo: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 9:
		var angle: float = TAU * float(i) / 9.0
		CreatureMeshes.ball(halo, Vector3(cos(angle) * 5.2, 5.2 + 0.7 * sin(angle * 3.0), sin(angle) * 5.2), Vector3.ONE * 0.28, Color("ffe27a"), 7, 5, Color("ffe27a"))
	MeshUtils.add_mesh_instance(root, halo.to_mesh(), CreatureMeshes.glow_material(), "Halo").visible = false
	_flowers.append(root)
	_bloomed.append(false)
	_flower_squash.append(0.0)


# --- Air -------------------------------------------------------------------

func _tick_air(at: Vector3, delta: float) -> void:
	var lift: float = 0.0
	for spot: Vector2 in LawnLayout.UPDRAFTS:
		var gap: float = Vector2(at.x, at.z).distance_to(spot)
		if gap < UPDRAFT_RADIUS:
			var height: float = at.y - _world.sample_height(spot.x, spot.y)
			lift = UPDRAFT_SPEED * (1.0 - smoothstep(UPDRAFT_HEIGHT * 0.8, UPDRAFT_HEIGHT, height))
	_player.updraft = lift
	_pose_columns(at)
	for i: int in _down.size():
		_down_wait[i] = maxf(_down_wait[i] - delta, 0.0)
		_down[i].visible = _down_wait[i] <= 0.0
		_down[i].rotation.y = _time * 0.7
		if _down[i].visible and at.distance_to(_down[i].position + Vector3.UP * 2.5) < 4.0:
			_down_wait[i] = 14.0
			_player.launch(Vector3(_player.velocity.x, 92.0, _player.velocity.z), 0.5)
			_player.float_time = FLOAT_SECONDS
			collected.emit("thistledown", i, at)
	_parachute.visible = _player.float_time > 0.0
	if _parachute.visible:
		_parachute.global_position = at + Vector3.UP * 1.0
		_parachute.rotation = Vector3(0.12 * sin(_time * 2.1), _time * 0.9, 0.12 * cos(_time * 1.7))


func _pose_columns(at: Vector3) -> void:
	for index: int in _columns.size():
		var spot: Vector2 = LawnLayout.UPDRAFTS[index]
		var near: bool = Vector2(at.x, at.z).distance_to(spot) < 110.0
		_columns[index].visible = near
		if not near:
			continue
		for i: int in SPECKS_PER_COLUMN:
			var seed_a: float = MathNoise.hash01(i, index, 12)
			var u: float = fposmod(_time * 0.22 * (0.7 + 0.6 * seed_a) + seed_a * 7.0, 1.0)
			var angle: float = seed_a * TAU + u * 7.0
			var r: float = UPDRAFT_RADIUS * (0.35 + 0.55 * MathNoise.hash01(i, index, 13))
			var size: float = 0.95 * minf(u * 9.0, 1.0) * (1.0 - u * u)
			_columns[index].multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, size * 3.0, size).maxf(0.001)), Vector3(cos(angle) * r, u * UPDRAFT_HEIGHT, sin(angle) * r)))


func _build_columns() -> void:
	var speck: SphereMesh = SphereMesh.new()
	speck.radius = 0.5
	speck.height = 1.0
	speck.radial_segments = 6
	speck.rings = 3
	var material: StandardMaterial3D = _bright(Color(1.0, 0.86, 0.42, 0.75))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for spot: Vector2 in LawnLayout.UPDRAFTS:
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = speck
		multi.instance_count = SPECKS_PER_COLUMN
		multi.custom_aabb = AABB(Vector3(-UPDRAFT_RADIUS, -2.0, -UPDRAFT_RADIUS), Vector3(UPDRAFT_RADIUS * 2.0, UPDRAFT_HEIGHT + 6.0, UPDRAFT_RADIUS * 2.0))
		var column: MultiMeshInstance3D = MultiMeshInstance3D.new()
		column.name = "Updraft%d" % _columns.size()
		column.multimesh = multi
		column.material_override = material
		column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		column.position = _at(spot, 0.0)
		add_child(column)
		_columns.append(column)
	# A sun-warmed slate shows where each column starts.
	for spot: Vector2 in LawnLayout.UPDRAFTS:
		var slate: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_rock(slate, Vector3.ZERO, Vector3(5.4, 0.9, 5.0), int(spot.x) + 200, Color("a8705a"), 14, 6)
		MeshUtils.add_solid(self, slate.to_mesh(), CreatureMeshes.body_material(), "WarmStone", GameConfig.SurfaceType.TERRACOTTA, Transform3D(Basis.IDENTITY, _at(spot, 0.1)))


static func _thistledown() -> Node3D:
	var root: Node3D = Node3D.new()
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.9, 0.0), Vector3(0.0, 5.2, 0.0)]), PackedFloat32Array([0.12, 0.3, 0.06]), 6, Color("7a5a3a"), Color("e9e2d0"))
	for i: int in 16:
		var angle: float = TAU * float(i) / 16.0
		var out: Vector3 = Vector3(cos(angle) * 3.3, 6.4 + 0.5 * float(i % 2), sin(angle) * 3.3)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 5.2, 0.0), out]), PackedFloat32Array([0.07, 0.04]), 4, Color("f4f0e6"), Color.WHITE)
		MeshUtils.add_leaf(soup, out * Vector3(0.6, 1.0, 0.6) + Vector3.DOWN * 0.4, out * Vector3(1.15, 1.0, 1.15) + Vector3.UP * 0.3, Vector3.UP, 0.35, 0.1, Color.WHITE, Color.WHITE, 3)
	MeshUtils.add_mesh_instance(root, soup.to_mesh(), CreatureMeshes.body_material(), "Down")
	return root


# --- Quest things ----------------------------------------------------------

func _tick_quest_items(at: Vector3) -> void:
	for i: int in _seeds.size():
		if _seeds[i].visible:
			_seeds[i].rotation.y = _time * 1.5
			if at.distance_to(_seeds[i].position) < 3.8:
				_seeds[i].visible = false
				collected.emit("seed", i, at)
	for i: int in _letters.size():
		if _letters[i].visible:
			_letters[i].rotation.y = sin(_time) * 0.6
			if at.distance_to(_letters[i].position) < 9.5:
				_letters[i].visible = false
				collected.emit("letter", i, at)


func _tick_lanterns(at: Vector3, delta: float) -> void:
	glow = maxf(glow - delta, 0.0)
	_glow_light.visible = glow > 0.0
	if glow <= 0.0:
		return
	_glow_light.global_position = at + Vector3.UP * 3.0
	_glow_light.light_energy = 2.4 * clampf(glow / 8.0, 0.15, 1.0)
	for i: int in _lanterns.size():
		if Vector2(at.x - _lanterns[i].position.x, at.z - _lanterns[i].position.z).length() > 5.5 or at.y - _lanterns[i].position.y > 14.0:
			continue
		glow = GLOW_SECONDS
		if not _lit[i]:
			_set_lit(i, true)
			lantern_lit.emit(i)


func _set_lit(index: int, on: bool) -> void:
	_lit[index] = on
	(_lanterns[index].get_node(^"Flame") as Node3D).visible = on
	(_lanterns[index].get_node(^"Light") as Node3D).visible = on


func _build_lantern(index: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Lantern%d" % index
	root.position = _at(LawnLayout.LANTERNS[index], 0.0)
	add_child(root)
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -1.0, 0.0), Vector3(-0.6, 5.0, 0.0), Vector3(0.4, 9.4, 0.0), Vector3(2.2, 9.6, 0.0)]), PackedFloat32Array([0.5, 0.38, 0.28, 0.16]), 8, Color("5b6b3a"), Color("8a9a55"))
	for i: int in 5:
		var angle: float = TAU * float(i) / 5.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		MeshUtils.add_leaf(soup, Vector3(2.2, 9.6, 0.0), Vector3(2.2, 6.4, 0.0) + out * 0.5, out, 0.85, 1.0, Color("c9743a"), Color("e8a050"), 6)
	MeshUtils.add_solid(root, soup.to_mesh(), CreatureMeshes.body_material(), "Stalk", GameConfig.SurfaceType.WET_GRASS)
	var flame: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(flame, Vector3(2.2, 7.9, 0.0), Vector3(0.9, 1.2, 0.9), Color("fbff9a"), 12, 7, Color("e8f05a"))
	MeshUtils.add_mesh_instance(root, flame.to_mesh(), CreatureMeshes.glow_material(), "Flame")
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color("f0ff9a")
	light.omni_range = 18.0
	light.light_energy = 1.8
	light.position = Vector3(2.2, 7.0, 0.0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	root.add_child(light)
	_lanterns.append(root)
	_lit.append(false)
	_set_lit(index, false)


# Larvae walk exactly where the beetle walked, so they can follow it anywhere.
func _tick_larvae(at: Vector3, delta: float) -> void:
	var foot: Vector3 = at - _player.current_up * GameConfig.GROUND_CLEARANCE
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(foot) > TRAIL_STEP:
		_trail.append(foot)
		_trail_up.append(_player.current_up)
		if _trail.size() > 60:
			_trail.remove_at(0)
			_trail_up.remove_at(0)
	following = 0
	for i: int in _larvae.size():
		if _larva_state[i] == 0:
			_larvae[i].rotation.y += sin(_time * 1.3 + float(i)) * delta
			if at.distance_to(_larvae[i].position) < 5.0:
				_larva_state[i] = 1
				collected.emit("larva", i, at)
		if _larva_state[i] != 1:
			continue
		following += 1
		var slot: int = maxi(_trail.size() - 1 - following * LARVA_GAP, 0)
		var goal: Vector3 = _trail[slot]
		var ahead: Vector3 = _trail[mini(slot + 2, _trail.size() - 1)] - _larvae[i].position
		var up: Vector3 = _trail_up[slot]
		_larvae[i].position = _larvae[i].position.lerp(goal, MathNoise.damp(9.0, delta))
		if ahead.length() > 0.4:
			var facing: Basis = Basis.looking_at(MathNoise.tangent(ahead, up, MathNoise.any_tangent(up)), up)
			_larvae[i].basis = Basis(_larvae[i].basis.get_rotation_quaternion().slerp(facing.get_rotation_quaternion(), MathNoise.damp(9.0, delta)))
		if at.distance_to(_larva_home) < 10.0:
			_larva_state[i] = 2
			collected.emit("larva_home", i, at)
			larva_home.emit()


func _pickup(at: Vector3, mesh: ArrayMesh) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = at
	root.visible = false
	add_child(root)
	MeshUtils.add_mesh_instance(root, mesh, CreatureMeshes.body_material(), "Item")
	var halo: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ring(halo, Vector3.ZERO, 2.1, 0.09, Color("ffe9a0"))
	MeshUtils.add_mesh_instance(root, halo.to_mesh(), CreatureMeshes.glow_material(), "Halo")
	return root


static func _seed_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.05, -1.2), Vector2(0.75, -0.5), Vector2(0.8, 0.2), Vector2(0.3, 1.1), Vector2(0.0, 1.4)]), 10, Color("8a5a30"), Color("e3bd76"))
	return soup.to_mesh()


static func _letter_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_box(soup, Transform3D.IDENTITY, Vector3(2.6, 1.8, 0.14), UiKit.PAPER)
	MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.09)), Vector3(0.5, 0.5, 0.06), Color("c0392b"))
	MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.09)), Vector3(0.5, 0.5, 0.06), Color("c0392b"))
	return soup.to_mesh()


static func _bright(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _at(spot: Vector2, lift: float) -> Vector3:
	return Vector3(spot.x, _world.sample_height(spot.x, spot.y) + lift, spot.y)
