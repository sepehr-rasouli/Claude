class_name SkyHazards
extends Node3D
## Things that come from above: a finch that hunts anything in the open, and
## rain drops as big as the beetle. Both give a warning first.

signal bird_warned
signal bird_struck(from: Vector3)
signal bird_missed(hidden: bool)
signal drop_hit(from: Vector3)

const WARNING_SECONDS: float = 4.5
const SWOOP_SECONDS: float = 1.5
const DROP_SECONDS: float = 1.15
const DROP_RADIUS: float = 3.4
const DROPS: int = 5

var bird_enabled: bool = true
## Seconds until the next visit.
var bird_wait: float = 100.0

var _player: BugController
var _weather: WeatherAtmosphere
var _height_fn: Callable
var _bird: Node3D
var _bird_shadow: MeshInstance3D
var _bird_clock: float = -1.0
var _bird_decided: bool = false
var _bird_heading: Vector3 = Vector3.FORWARD
var _target: Vector3 = Vector3.ZERO
var _rings: Array[MeshInstance3D] = []
var _beads: Array[MeshInstance3D] = []
var _clocks: Array[float] = []
var _drop_wait: float = 1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(player: BugController, weather: WeatherAtmosphere, height_fn: Callable) -> void:
	_player = player
	_weather = weather
	_height_fn = height_fn
	_rng.seed = 515
	_bird = Node3D.new()
	_bird.name = "Finch"
	add_child(_bird)
	CreatureMeshes.build("bird", _bird)
	_bird.visible = false
	_bird_shadow = _disc(1.0, Color(0.05, 0.04, 0.03, 0.42), "BirdShadow")
	for i: int in DROPS:
		_rings.append(_disc(DROP_RADIUS, Color(0.75, 0.90, 1.0, 0.45), "DropMark%d" % i))
		var bead: SphereMesh = SphereMesh.new()
		bead.radius = 1.7
		bead.height = 4.4
		bead.radial_segments = 12
		bead.rings = 6
		var glass: StandardMaterial3D = StandardMaterial3D.new()
		glass.albedo_color = Color(0.80, 0.92, 1.0, 0.75)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.05
		var drop: MeshInstance3D = MeshUtils.add_mesh_instance(self, bead, glass, "Drop%d" % i)
		drop.visible = false
		_beads.append(drop)
		_clocks.append(-1.0)


func is_bird_near() -> bool:
	return _bird_clock >= 0.0


func call_bird() -> void:
	_bird_clock = 0.0
	_bird_decided = false
	_bird_heading = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	bird_warned.emit()


func _physics_process(delta: float) -> void:
	_tick_bird(delta)
	_tick_drops(delta)


func _tick_bird(delta: float) -> void:
	var at: Vector3 = _player.global_position
	if _bird_clock < 0.0:
		var fair: bool = bird_enabled and _weather.get_rain_intensity() < 0.2 and _weather.get_darkness() < 0.4 and not _player.area_bounds.has_volume()
		bird_wait -= delta if fair else 0.0
		if bird_wait <= 0.0:
			bird_wait = _rng.randf_range(80.0, 130.0)
			call_bird()
		return
	_bird_clock += delta
	if _bird_clock < WARNING_SECONDS:
		# The shadow circles in and tightens over the beetle.
		var u: float = _bird_clock / WARNING_SECONDS
		var angle: float = _bird_clock * 2.4
		var offset: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * lerpf(26.0, 0.0, smoothstep(0.2, 1.0, u))
		_place_disc(_bird_shadow, at + offset, lerpf(13.0, 8.0, u))
		_target = at
		return
	var s: float = (_bird_clock - WARNING_SECONDS) / SWOOP_SECONDS
	_bird.visible = true
	var along: float = lerpf(-170.0, 190.0, s)
	_bird.position = _target + _bird_heading * along + Vector3.UP * (7.5 + pow(absf(along) / 14.0, 1.7))
	_bird.basis = Basis.looking_at(_bird_heading + Vector3.UP * (signf(along) * 0.35), Vector3.UP)
	_place_disc(_bird_shadow, _bird.position, 9.0)
	if not _bird_decided and s >= 0.47:
		_bird_decided = true
		var hidden: bool = _player.is_hidden()
		if hidden or _player.is_sheltered(60.0) or at.distance_to(_target) > 15.0:
			bird_missed.emit(hidden)
		else:
			bird_struck.emit(_bird.position)
	if s >= 1.0:
		_bird_clock = -1.0
		_bird.visible = false
		_bird_shadow.visible = false


func _tick_drops(delta: float) -> void:
	_drop_wait -= delta
	if _drop_wait <= 0.0 and _weather.get_rain_intensity() > 0.6 and not _player.area_bounds.has_volume():
		_drop_wait = _rng.randf_range(0.45, 0.95)
		for i: int in DROPS:
			if _clocks[i] < 0.0:
				_clocks[i] = 0.0
				var out: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * 17.0 * sqrt(_rng.randf())
				var lead: Vector3 = _player.velocity * 0.7
				_place_disc(_rings[i], _player.global_position + Vector3(out.x + lead.x, 0.0, out.y + lead.z), 0.2)
				break
	for i: int in DROPS:
		if _clocks[i] < 0.0:
			continue
		_clocks[i] += delta
		var u: float = _clocks[i] / DROP_SECONDS
		var ground: Vector3 = _rings[i].position
		_rings[i].scale = Vector3.ONE * lerpf(0.2, 1.0, minf(u, 1.0))
		_beads[i].visible = u > 0.55 and u < 1.0
		_beads[i].position = ground + Vector3.UP * lerpf(75.0, 1.0, clampf((u - 0.55) / 0.45, 0.0, 1.0))
		if u < 1.0:
			continue
		_clocks[i] = -1.0
		_rings[i].visible = false
		_beads[i].visible = false
		var gap: float = _player.global_position.distance_to(ground)
		if gap < 45.0:
			ProceduralAudio.play_sfx("dew_splash", _rng.randf_range(0.55, 0.8), -10.0 - gap * 0.3)
		if gap < DROP_RADIUS + 0.6 and not _player.is_sheltered(60.0):
			drop_hit.emit(ground)


func _disc(radius: float, color: Color, node_name: String) -> MeshInstance3D:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.albedo_texture = _soft_disc()
	material.no_depth_test = false
	var disc: MeshInstance3D = MeshUtils.add_mesh_instance(self, quad, material, node_name)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.visible = false
	return disc


func _place_disc(disc: MeshInstance3D, over: Vector3, size: float) -> void:
	var at: Vector3 = Vector3(over.x, _height_fn.call(over.x, over.z), over.z)
	var up: Vector3 = Critter.ground_normal(_height_fn, at)
	disc.visible = true
	disc.position = at + up * 0.7
	disc.basis = Basis(MathNoise.arc(Vector3.UP, up)).scaled(Vector3.ONE * size)


static func _soft_disc() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.78, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture
