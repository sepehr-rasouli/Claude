class_name ChunkedScatter
extends Node3D
## One kind of small plant or stone spread over the whole garden, but planted
## only around the camera. The garden is a grid of blocks; a block is worked out
## on another thread when the beetle comes near and dropped again behind it, so
## the cost does not grow with the size of the map. The same block always grows
## the same plants. Instances sit in random order, so showing the first few of a
## block thins it evenly with distance.

const SPAN: float = 80.0
const NEAR: float = 95.0
const FAR: float = 190.0
const LOAD: float = 225.0
const DROP: float = 285.0
const FLOATS: int = 16
const MOST_JOBS: int = 3


## What to plant. Read by worker threads, so it never changes after build().
class Recipe:
	extends RefCounted
	var mesh: Mesh
	var material: Material
	var per_block: int = 0
	var seed_val: int = 0
	var sizes: Vector2 = Vector2.ONE
	var palette: Array[Color] = []
	## Plants grow in clumps; stones lie anywhere.
	var clumped: bool = true
	var tilt: float = 0.16
	## Height of the origin over the ground, plus a share of the size.
	var lift: float = -0.1
	var lift_by_size: float = 0.0
	var margin: float = 6.0
	var mask: ClearMask
	var height_fn: Callable


## Share of instances drawn in distant blocks. 0 hides them.
var far_share: float = 0.35
var density: float = 1.0

var _recipe: Recipe
var _side: int = 0
var _shadows: bool = false
var _live: Dictionary[int, MultiMeshInstance3D] = {}
var _counts: Dictionary[int, int] = {}
var _jobs: Dictionary[int, int] = {}
var _grown: Dictionary[int, Array] = {}


func build(recipe: Recipe) -> void:
	_recipe = recipe
	_side = roundi(2.0 * LandmarkData.WORLD_HALF / SPAN)


func set_shadows(on: bool) -> void:
	_shadows = on
	for block: int in _live:
		_live[block].cast_shadow = _shadow_mode()


## Instances over the whole garden, if all of it were planted at once.
func total() -> int:
	return _recipe.per_block * _side * _side


## Instances the renderer may draw from the last focus point.
func shown() -> int:
	var sum: int = 0
	for block: int in _live:
		sum += _live[block].multimesh.visible_instance_count if _live[block].visible else 0
	return sum


## Plants near blocks, drops far ones and thins those between. Cheap enough to
## call a few times a second. `now` waits until everything in range has grown.
func focus(at: Vector2, now: bool = false) -> void:
	for block: int in _live.keys():
		if at.distance_to(_middle(block)) > DROP:
			_live[block].queue_free()
			_live.erase(block)
			_counts.erase(block)
	_collect(now)
	var wanted: Array[int] = []
	for block: int in _side * _side:
		if at.distance_to(_middle(block)) < LOAD and not _live.has(block) and not _jobs.has(block):
			wanted.append(block)
	wanted.sort_custom(func(a: int, b: int) -> bool: return at.distance_squared_to(_middle(a)) < at.distance_squared_to(_middle(b)))
	for block: int in wanted:
		if _jobs.size() >= MOST_JOBS and not now:
			break
		var box: Array = []
		_grown[block] = box
		_jobs[block] = WorkerThreadPool.add_task(_grow.bind(_recipe, block, _side, box), now, "Plants")
	if now:
		_collect(true)
	for block: int in _live:
		var gap: float = at.distance_to(_middle(block))
		var share: float = density * lerpf(1.0, far_share, smoothstep(NEAR, FAR, gap))
		var count: int = int(float(_counts[block]) * clampf(share, 0.0, 1.0))
		_live[block].visible = count > 0
		if count > 0 and _live[block].multimesh.visible_instance_count != count:
			_live[block].multimesh.visible_instance_count = count


func _exit_tree() -> void:
	for block: int in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[block])
	_jobs.clear()
	_grown.clear()


func _collect(wait: bool) -> void:
	for block: int in _jobs.keys():
		if not wait and not WorkerThreadPool.is_task_completed(_jobs[block]):
			continue
		WorkerThreadPool.wait_for_task_completion(_jobs[block])
		_jobs.erase(block)
		var buffer: PackedFloat32Array = _grown[block][0]
		_grown.erase(block)
		_plant(block, buffer)


func _plant(block: int, buffer: PackedFloat32Array) -> void:
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = "Block%d" % block
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _recipe.mesh
	multi.instance_count = buffer.size() / FLOATS
	if not buffer.is_empty():
		multi.buffer = buffer
	instance.multimesh = multi
	instance.material_override = _recipe.material
	instance.extra_cull_margin = _recipe.margin
	instance.cast_shadow = _shadow_mode()
	add_child(instance)
	_live[block] = instance
	_counts[block] = multi.instance_count


func _shadow_mode() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _middle(block: int) -> Vector2:
	return (Vector2(float(block % _side), float(block / _side)) + Vector2.ONE * 0.5) * SPAN - Vector2.ONE * LandmarkData.WORLD_HALF


# Runs on a worker thread. Rows of a transform, then the colour, as MultiMesh
# keeps them.
static func _grow(recipe: Recipe, block: int, side: int, box: Array) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(recipe.seed_val, block))
	var corner: Vector2 = Vector2(float(block % side), float(block / side)) * SPAN - Vector2.ONE * LandmarkData.WORLD_HALF
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var count: int = 0
	var tries: int = 0
	while count < recipe.per_block and tries < recipe.per_block * 5:
		tries += 1
		var x: float = corner.x + rng.randf() * SPAN
		var z: float = corner.y + rng.randf() * SPAN
		if recipe.mask.is_blocked(x, z):
			continue
		# Clumps read as lawn; an even spread reads as confetti.
		if recipe.clumped and rng.randf() > smoothstep(0.40, 0.66, MathNoise.fbm2(x * 0.045, z * 0.045, 2, recipe.seed_val)):
			continue
		var size: float = rng.randf_range(recipe.sizes.x, recipe.sizes.y)
		var basis: Basis = (Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-recipe.tilt, recipe.tilt))).scaled(Vector3.ONE * size)
		var y: float = float(recipe.height_fn.call(x, z)) + recipe.lift + recipe.lift_by_size * size
		var tint: Color = recipe.palette[rng.randi() % recipe.palette.size()].lightened(rng.randf() * 0.12).srgb_to_linear()
		buffer.append_array([basis.x.x, basis.y.x, basis.z.x, x, basis.x.y, basis.y.y, basis.z.y, y, basis.x.z, basis.y.z, basis.z.z, z, tint.r, tint.g, tint.b, 1.0])
		count += 1
	box.append(buffer)
