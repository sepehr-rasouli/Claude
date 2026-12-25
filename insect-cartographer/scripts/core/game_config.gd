extends Node
## Shared constants, enums and tuning tables (autoload `GameConfig`).
## World units are millimetres: the beetle is roughly 4 units long.

enum SurfaceType { DRY_WOOD, WET_GRASS, RUSTED_IRON, PAINTED_ENAMEL, TERRACOTTA, DAMP_MOSS, SILK_LINE }
enum QualityTier { LOW, MEDIUM, HIGH }

const LAYER_WORLD: int = 1
const LAYER_GRASS: int = 2
const LAYER_PLAYER: int = 4
const LAYER_SILK: int = 8
const LAYER_DEW: int = 16
const LAYER_BEACON: int = 32
const LAYER_CURIO: int = 64
## Everything the camera, the feet and silk anchors can touch.
const PROBE_MASK: int = LAYER_WORLD | LAYER_GRASS

const BASIN_HALF_EXTENT: float = 900.0
const SUN_DIR: Vector3 = Vector3(-0.748, 0.407, -0.524)

const PLAYER_WALK_SPEED: float = 21.0
const GRAVITY_ACCEL: float = 195.0
const TERMINAL_FALL_SPEED: float = 160.0
const GLIDE_FALL_CAP: float = 30.0
const GLIDE_SPEED: float = 34.0
const JUMP_UP_IMPULSE: float = 76.0
const JUMP_FWD_IMPULSE: float = 20.0
const GROUND_CLEARANCE: float = 0.95

const MAX_SILK_SPAN: float = 150.0
const MIN_SILK_SPAN: float = 14.0
const MAX_SILK_LINES: int = 12
const MAX_HEARTS: int = 3
const HURT_GRACE: float = 1.8
const MAX_SPOOL: float = 100.0
const SPOOL_BASE_COST: float = 12.0
const SPOOL_PER_MM: float = 0.18
const SPOOL_REFUND_RATIO: float = 0.75

const WETNESS_DECAY_RATE: float = 1.0 / 4.2
const RESCUE_Y: float = -85.0
const SURVEY_HOLD_SEC: float = 2.0
const CURIO_HOLD_SEC: float = 0.6

const COYOTE_TIME: float = 0.10
const JUMP_BUFFER_TIME: float = 0.10
const JUMP_RELATCH_LOCK: float = 0.12
## Extra probe reach, in world units, before the feet give up on a surface.
const DETACH_HYSTERESIS: float = 0.35
const DETACH_RELATCH_LOCK: float = 0.22

# grip: how quickly velocity follows the stick. slick: share of gravity that
# drags the beetle downhill. wet_loss: grip lost when fully wet.
const _SURFACES: Dictionary = {
	SurfaceType.DRY_WOOD: {"name": "Dry wood", "grip": 1.0, "speed_mult": 1.0, "slick": 0.0, "wet_loss": 0.20},
	SurfaceType.WET_GRASS: {"name": "Grass", "grip": 0.88, "speed_mult": 0.94, "slick": 0.0, "wet_loss": 0.30},
	SurfaceType.RUSTED_IRON: {"name": "Rusted iron", "grip": 0.95, "speed_mult": 0.98, "slick": 0.0, "wet_loss": 0.25},
	SurfaceType.PAINTED_ENAMEL: {"name": "Enamel", "grip": 0.34, "speed_mult": 1.08, "slick": 0.30, "wet_loss": 0.45},
	SurfaceType.TERRACOTTA: {"name": "Stone and clay", "grip": 1.0, "speed_mult": 1.0, "slick": 0.0, "wet_loss": 0.10},
	SurfaceType.DAMP_MOSS: {"name": "Moss", "grip": 0.92, "speed_mult": 0.90, "slick": 0.0, "wet_loss": 0.12},
	SurfaceType.SILK_LINE: {"name": "Silk", "grip": 1.0, "speed_mult": 0.78, "slick": 0.0, "wet_loss": 0.10},
}

const _QUALITY: Dictionary = {
	QualityTier.LOW: {
		"name": "Low", "blades": 1900, "clover": 560, "flowers": 150, "motes": 60, "drizzle": 70,
		"pebbles": 160, "shadow_size": 1024, "shadow_distance": 110.0, "render_scale": 0.75,
		"msaa": 0, "dof": false, "glow": false, "grass_shadows": false,
	},
	QualityTier.MEDIUM: {
		"name": "Balanced", "blades": 4600, "clover": 1450, "flowers": 380, "motes": 120, "drizzle": 130,
		"pebbles": 320, "shadow_size": 2048, "shadow_distance": 170.0, "render_scale": 0.9,
		"msaa": 1, "dof": false, "glow": true, "grass_shadows": false,
	},
	QualityTier.HIGH: {
		"name": "Lush", "blades": 8200, "clover": 2500, "flowers": 700, "motes": 180, "drizzle": 200,
		"pebbles": 520, "shadow_size": 4096, "shadow_distance": 230.0, "render_scale": 1.0,
		"msaa": 2, "dof": true, "glow": true, "grass_shadows": true,
	},
}


func get_surface_params(surface: int) -> Dictionary:
	var fallback: Dictionary = _SURFACES[SurfaceType.DRY_WOOD]
	return _SURFACES.get(surface, fallback)


func get_quality_params(tier: int) -> Dictionary:
	return _QUALITY[clampi(tier, QualityTier.LOW, QualityTier.HIGH)]
