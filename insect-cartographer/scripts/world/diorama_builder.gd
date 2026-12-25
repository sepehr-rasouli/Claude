class_name DioramaBuilder
extends WorldRoot
## Checkpoint B: the finished lawn. Same contract as GreyboxRoot, dressed with
## props, grass, weather and a starter bridge between the Twin Silk Posts.

const TERRAIN_RES: int = 56
const SEED: int = 1207
const MOOD_SECONDS: float = 95.0
# x, z, height, lean, yaw
const HERO_BLADES: Array[Array] = [
	[-14.0, -18.0, 34.0, 0.9, 0.6], [-20.0, -11.0, 42.0, 0.7, 1.4], [26.0, -6.0, 30.0, 1.1, -0.8],
	[2.0, 30.0, 38.0, 0.8, 2.6], [-22.0, 12.0, 46.0, 0.8, -2.0], [40.0, 4.0, 40.0, 0.9, 3.6],
	[62.0, 30.0, 48.0, 0.8, -1.2], [-6.0, -44.0, 44.0, 0.9, 0.2], [38.0, -62.0, 36.0, 1.0, 1.9],
	[-78.0, 4.0, 50.0, 0.7, 0.9], [-44.0, 72.0, 40.0, 1.0, 2.2], [24.0, 66.0, 45.0, 0.9, -2.7],
]

var weather: WeatherAtmosphere
var props: PropsBuilder
var grass: GrassField

var _post_tops: Array[Vector3] = []
var _wetness: float = -1.0


func _terrain_res() -> int:
	return TERRAIN_RES


func get_scene_refs() -> Dictionary:
	var refs: Dictionary = super()
	refs["weather"] = weather
	refs["props"] = props
	refs["grass"] = grass
	return refs


func _build_scenery() -> void:
	weather = WeatherAtmosphere.new()
	weather.name = "WeatherAtmosphere"
	add_child(weather)
	weather.setup(sun, world_env)
	weather.set_auto_cycle(true, MOOD_SECONDS)

	props = PropsBuilder.new()
	props.name = "Props"
	add_child(props)
	props.build_moss_camp(_ground(LandmarkData.position_of("moss_home")))
	props.build_bottle_cap(_ground(LandmarkData.position_of("bottle_cap_ridge")), _ground(LandmarkData.CAP_RAMP_BASE))
	props.build_dew_cistern(_ground(LandmarkData.position_of("dew_basin")))
	props.build_thistle_spire(_ground(LandmarkData.position_of("thistle_top")))
	props.build_bark_arch(_ground(LandmarkData.position_of("bark_overhang")))
	_post_tops = props.build_silk_wayposts(_ground(LandmarkData.SILK_POST_A), _ground(LandmarkData.SILK_POST_B))
	props.build_curio_shrine(_ground(LandmarkData.position_of("curio_elytra")))
	var clearings: Array[Vector3] = LandmarkData.exclusions()
	var placements: Array[Dictionary] = []
	for row: Array in HERO_BLADES:
		placements.append({"pos": Vector2(row[0], row[1]), "height": row[2], "lean": row[3], "yaw": row[4]})
		clearings.append(Vector3(float(row[0]), float(row[1]), 4.0))
	props.scatter_micro_props(sample_height, WORLD_HALF, clearings, SEED, GameConfig.QualityTier.MEDIUM)
	props.build_garden_giants(sample_height)

	grass = GrassField.new()
	grass.name = "GrassField"
	add_child(grass)
	grass.build(sample_height, clearings, SEED)
	grass.build_hero_blades(sample_height, placements)

	for entry: Dictionary in LandmarkData.LANDMARKS:
		var beacon: LandmarkBeacon = LandmarkBeacon.new()
		beacon.setup(entry["id"], entry["kind"], entry["title"], entry["note"], entry["accent"], false)
		beacon.position = props.beacon_points[entry["id"]]
		add_child(beacon)
		_beacons.append(beacon)


func _build_starter_silk() -> void:
	silk.create_line(_post_tops[0], _post_tops[1], 1.2, true)


func _wire() -> void:
	super()
	weather.attach_target(player)


func _apply_scene_settings(quality: int, reduced_motion: bool) -> void:
	weather.apply_settings(quality, reduced_motion)
	props.apply_settings(quality, reduced_motion)
	grass.apply_settings(quality, reduced_motion)


func _process(_delta: float) -> void:
	var wet: float = weather.get_ground_wetness()
	if absf(wet - _wetness) < 0.004:
		return
	_wetness = wet
	grass.set_wetness_sheen(wet)
	set_ground_wetness(wet)


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, sample_height(at.x, at.y), at.y)
