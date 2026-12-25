class_name LandmarkBeacon
extends Node3D
## A chartable place. Uncharted beacons pulse; charted ones settle into a
## moss-and-brass collar. Beacons never collide.

signal discovered(beacon_id: String, title: String)

const CHARTED_CORE_COLOR: Color = Color("4d6e3f")
const CHARTED_RING_COLOR: Color = Color("cfa246")
const CELEBRATE_TIME: float = 1.15

var beacon_id: String = ""
var kind: String = "camp_moss"
var title: String = ""
var note: String = ""
var accent: Color = Color("d9a441")
var survey_radius: float = 13.0
var hold_seconds: float = GameConfig.SURVEY_HOLD_SEC

var _discovered: bool = false
var _celebrate: float = -1.0
var _time: float = 0.0
var _core: MeshInstance3D
var _ring: MeshInstance3D
var _core_material: StandardMaterial3D
var _ring_material: StandardMaterial3D
var _reduced_motion: bool = false


func setup(id: String, stamp_kind: String, display_title: String, field_note: String, accent_color: Color, show_mesh: bool = true) -> void:
	beacon_id = id
	kind = stamp_kind
	title = display_title
	note = field_note
	accent = accent_color
	hold_seconds = GameConfig.CURIO_HOLD_SEC if kind == "curio" else GameConfig.SURVEY_HOLD_SEC
	name = "Beacon_%s" % id
	_build_marker()
	if show_mesh:
		_build_silhouette()
	_apply_look(1.0 if _discovered else 0.0)


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func is_discovered() -> bool:
	return _discovered


func complete_discovery() -> void:
	if _discovered:
		return
	_discovered = true
	_celebrate = 0.0
	ProceduralAudio.play_sfx("curio_chime" if kind == "curio" else "landmark_chime", 1.0, -5.0)
	discovered.emit(beacon_id, title)


## Applies saved state with no sound, animation or signal.
func restore_discovered(found: bool) -> void:
	_discovered = found
	_celebrate = -1.0
	_apply_look(1.0 if found else 0.0)


func reset_discovery() -> void:
	restore_discovered(false)


func get_map_entry() -> Dictionary:
	return {
		"id": beacon_id,
		"kind": kind,
		"title": title,
		"note": note,
		"accent": accent,
		"pos": Vector2(global_position.x, global_position.z),
		"found": _discovered,
	}


func _process(delta: float) -> void:
	if _core == null:
		return
	_time = fposmod(_time + delta, 1000.0)
	var motion: float = 0.25 if _reduced_motion else 1.0
	var spin: float = 0.25 if _discovered else 1.1
	_ring.rotation = Vector3(0.35 * sin(_time * 0.7) * motion, _ring.rotation.y + spin * motion * delta, 0.0)
	var pop: float = 0.0
	if _celebrate >= 0.0:
		_celebrate += delta
		var u: float = clampf(_celebrate / CELEBRATE_TIME, 0.0, 1.0)
		pop = sin(u * PI) * motion
		_apply_look(u)
		if u >= 1.0:
			_celebrate = -1.0
	var pulse: float = 0.0 if _discovered else 0.10 * sin(_time * 3.0) * motion
	_core.scale = Vector3.ONE * (1.0 + pulse + pop * 0.5)
	_ring.scale = Vector3.ONE * (1.0 + pop * 1.4)


func _apply_look(charted: float) -> void:
	if _core_material == null:
		return
	_core_material.albedo_color = accent.lerp(CHARTED_CORE_COLOR, charted)
	_core_material.emission = accent
	_core_material.emission_energy_multiplier = lerpf(1.1, 0.0, charted)
	_ring_material.albedo_color = accent.lightened(0.35).lerp(CHARTED_RING_COLOR, charted)
	_ring_material.emission = accent.lightened(0.2)
	_ring_material.emission_energy_multiplier = lerpf(0.8, 0.0, charted)


func _build_marker() -> void:
	_core_material = _glow_material(0.35)
	_ring_material = _glow_material(0.3)
	_ring_material.metallic = 0.4
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.75
	sphere.height = 1.5
	sphere.radial_segments = 16
	sphere.rings = 8
	_core = MeshUtils.add_mesh_instance(self, sphere, _core_material, "Core")
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.62
	torus.rings = 28
	torus.ring_segments = 6
	_ring = MeshUtils.add_mesh_instance(self, torus, _ring_material, "Ring")
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _glow_material(roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.roughness = roughness
	material.emission_enabled = true
	return material


# Small stand-in shapes for scenes without PropsBuilder scenery.
func _build_silhouette() -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	var dark: Color = accent.darkened(0.35)
	match kind:
		"camp_moss":
			for i: int in 3:
				MeshUtils.add_rock(soup, Vector3(-1.4 + 1.4 * float(i), -2.2, 0.3 * float(i % 2)), Vector3(1.1, 0.8, 1.1), 40 + i, accent)
		"bottle_cap":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(2.2, -2.8), Vector2(1.9, -1.9), Vector2(0.0, -1.7)]), 16, dark, accent)
		"dew_cistern":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.7, -2.8), Vector2(2.1, -1.9), Vector2(1.5, -1.9), Vector2(0.0, -2.4)]), 14, dark, accent)
		"thistle_spire":
			for i: int in 7:
				var angle: float = TAU * float(i) / 7.0
				MeshUtils.add_leaf(soup, Vector3(0.0, -3.0, 0.0), Vector3(cos(angle) * 1.8, -1.2, sin(angle) * 1.8), Vector3.UP, 0.32, 0.2, dark, accent)
		"bark_arch":
			var points: PackedVector3Array = PackedVector3Array()
			var radii: PackedFloat32Array = PackedFloat32Array()
			for i: int in 9:
				var angle: float = PI * float(i) / 8.0
				points.append(Vector3(cos(angle) * 2.3, -2.6 + sin(angle) * 2.0, 0.0))
				radii.append(0.35)
			MeshUtils.add_tube(soup, points, radii, 6, dark, accent)
		"silk_anchor":
			for side: float in [-1.0, 1.0]:
				MeshUtils.add_tube(soup, PackedVector3Array([Vector3(side * 1.5, -3.2, 0.0), Vector3(side * 1.5, -1.3, 0.0)]), PackedFloat32Array([0.26, 0.18]), 6, dark, accent)
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-1.5, -1.5, 0.0), Vector3(0.0, -1.8, 0.0), Vector3(1.5, -1.5, 0.0)]), PackedFloat32Array([0.05, 0.05, 0.05]), 4, Color.WHITE, Color.WHITE)
		_:
			MeshUtils.add_leaf(soup, Vector3(-0.2, -3.0, 0.0), Vector3(0.4, -1.1, 0.0), Vector3.BACK, 0.8, 0.3, dark, accent)
	MeshUtils.add_mesh_instance(self, soup.to_mesh(), MeshUtils.vertex_color_material(0.8, 0.0, true), "Silhouette")
