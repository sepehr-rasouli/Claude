class_name ChunkedScatter
extends Node3D
## One kind of small plant or stone spread over the lawn as a grid of
## MultiMeshes. Blocks behind the camera are culled by the renderer, and
## blocks far away draw only part of their instances. Instances sit in random
## order, so showing the first few of a block thins it evenly.

const BLOCKS: int = 6
const NEAR: float = 95.0
const FAR: float = 190.0

## Share of instances drawn in distant blocks. 0 hides them.
var far_share: float = 0.35
var density: float = 1.0

var _blocks: Array[MultiMeshInstance3D] = []
var _centers: PackedVector2Array = PackedVector2Array()
var _counts: PackedInt32Array = PackedInt32Array()


func build(mesh: Mesh, material: Material, transforms: Array[Transform3D], colors: PackedColorArray, margin: float) -> void:
	var span: float = 2.0 * LandmarkData.WORLD_HALF / float(BLOCKS)
	var members: Array[PackedInt32Array] = []
	for i: int in BLOCKS * BLOCKS:
		members.append(PackedInt32Array())
	for i: int in transforms.size():
		var at: Vector3 = transforms[i].origin
		var bx: int = clampi(int((at.x + LandmarkData.WORLD_HALF) / span), 0, BLOCKS - 1)
		var bz: int = clampi(int((at.z + LandmarkData.WORLD_HALF) / span), 0, BLOCKS - 1)
		members[bz * BLOCKS + bx].append(i)
	for block: int in members.size():
		if members[block].is_empty():
			continue
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mesh
		multi.instance_count = members[block].size()
		for slot: int in members[block].size():
			multi.set_instance_transform(slot, transforms[members[block][slot]])
			multi.set_instance_color(slot, colors[members[block][slot]])
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "Block%d" % block
		instance.multimesh = multi
		instance.material_override = material
		instance.extra_cull_margin = margin
		add_child(instance)
		_blocks.append(instance)
		_counts.append(members[block].size())
		_centers.append((Vector2(float(block % BLOCKS), float(block / BLOCKS)) + Vector2.ONE * 0.5) * span - Vector2.ONE * LandmarkData.WORLD_HALF)


func set_shadows(on: bool) -> void:
	for block: MultiMeshInstance3D in _blocks:
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func total() -> int:
	var sum: int = 0
	for count: int in _counts:
		sum += count
	return sum


## Instances the renderer may draw from the last focus point.
func shown() -> int:
	var sum: int = 0
	for block: MultiMeshInstance3D in _blocks:
		sum += block.multimesh.visible_instance_count if block.visible else 0
	return sum


## Thins blocks by their distance from `at`. Cheap enough to call a few times
## a second.
func focus(at: Vector2) -> void:
	for i: int in _blocks.size():
		var gap: float = at.distance_to(_centers[i])
		var share: float = density * lerpf(1.0, far_share, smoothstep(NEAR, FAR, gap))
		var count: int = int(float(_counts[i]) * clampf(share, 0.0, 1.0))
		_blocks[i].visible = count > 0
		if count > 0 and _blocks[i].multimesh.visible_instance_count != count:
			_blocks[i].multimesh.visible_instance_count = count
