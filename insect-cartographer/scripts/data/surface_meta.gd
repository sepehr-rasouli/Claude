class_name SurfaceMeta
extends RefCounted
## Tags colliders with a GameConfig.SurfaceType and reads the tag back.

const KEY: StringName = &"surface_type"


static func tag(node: Node, surface: int) -> void:
	node.set_meta(KEY, surface)


static func read(collider: Object, default_surface: int = 0) -> int:
	if collider != null and collider.has_meta(KEY):
		return int(collider.get_meta(KEY))
	return default_surface


## Accepts the surface names used across the handoff notes.
static func from_name(surface_name: String) -> int:
	match surface_name.to_upper():
		"DRY_WOOD", "BARK", "WOOD":
			return GameConfig.SurfaceType.DRY_WOOD
		"WET_GRASS", "GRASS":
			return GameConfig.SurfaceType.WET_GRASS
		"RUSTED_IRON", "IRON", "BRASS":
			return GameConfig.SurfaceType.RUSTED_IRON
		"PAINTED_ENAMEL", "ENAMEL":
			return GameConfig.SurfaceType.PAINTED_ENAMEL
		"TERRACOTTA", "STONE", "CLAY":
			return GameConfig.SurfaceType.TERRACOTTA
		"DAMP_MOSS", "MOSS":
			return GameConfig.SurfaceType.DAMP_MOSS
		"SILK_LINE", "SILK":
			return GameConfig.SurfaceType.SILK_LINE
	return GameConfig.SurfaceType.DRY_WOOD
