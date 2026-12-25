class_name DewdropNode
extends Area3D
## A bead of dew. Brushing it splashes the beetle; loose beads pop and condense
## again, basins stay put.

signal splashed(actor: Node3D)
signal condensed

const BURST_DURATION: float = 0.65
const BURST_COUNT: int = 7
const BASIN_COOLDOWN: float = 1.2
const CONDENSE_TIME: float = 1.4

var drop_radius: float = 1.6
var wetness_amount: float = 0.6
var can_pop: bool = true
var respawn_time: float = 18.0

var _available: bool = true
var _cooldown: float = 0.0
var _burst_time: float = -1.0
var _grow: float = 1.0
var _bead: MeshInstance3D
var _shape: SphereShape3D
var _splash: Array[MeshInstance3D] = []
var _splash_dirs: PackedVector3Array = PackedVector3Array()
var _reduced_motion: bool = false

static var _shared_mesh: SphereMesh


func _init() -> void:
	collision_layer = 0
	collision_mask = GameConfig.LAYER_PLAYER
	monitoring = true
	monitorable = false


func _ready() -> void:
	if _shared_mesh == null:
		_shared_mesh = SphereMesh.new()
		_shared_mesh.radius = 1.0
		_shared_mesh.height = 2.0
		_shared_mesh.radial_segments = 20
		_shared_mesh.rings = 10
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.75, 0.92, 0.95, 0.5)
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fallback.roughness = 0.05
	var material: Material = MeshUtils.shader_material("res://shaders/dewdrop.gdshader", fallback)
	_bead = MeshUtils.add_mesh_instance(self, _shared_mesh, material, "Bead")
	_bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bead.visibility_range_end = 150.0
	_shape = SphereShape3D.new()
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = _shape
	add_child(collider)
	for i: int in BURST_COUNT:
		var droplet: MeshInstance3D = MeshUtils.add_mesh_instance(self, _shared_mesh, material, "Droplet%d" % i)
		droplet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		droplet.visible = false
		_splash.append(droplet)
		var angle: float = TAU * float(i) / float(BURST_COUNT)
		_splash_dirs.append(Vector3(cos(angle), 1.1 + 0.4 * float(i % 3), sin(angle)))
	body_entered.connect(_on_body_entered)
	_apply_size()
	set_process(false)


func setup(radius: float, wetness: float, can_pop_drop: bool = true, respawn: float = 18.0) -> void:
	drop_radius = maxf(radius, 0.1)
	wetness_amount = clampf(wetness, 0.0, 1.0)
	can_pop = can_pop_drop
	respawn_time = maxf(respawn, 0.1)
	if _bead != null:
		_apply_size()


func is_available() -> bool:
	return _available


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


## Hide the bead itself, for basins that already have a water surface.
func set_bead_visible(shown: bool) -> void:
	_bead.visible = shown


func trigger_splash(actor: Node3D) -> bool:
	if not _available:
		return false
	_available = false
	_cooldown = respawn_time if can_pop else BASIN_COOLDOWN
	_burst_time = 0.0
	if can_pop:
		_bead.visible = false
	for droplet: MeshInstance3D in _splash:
		droplet.visible = not _reduced_motion
	if actor != null and actor.has_method(&"apply_dew_splash"):
		actor.call(&"apply_dew_splash", wetness_amount)
	ProceduralAudio.play_sfx("dew_splash", randf_range(0.9, 1.15), -6.0)
	set_process(true)
	splashed.emit(actor)
	return true


## Makes the drop whole again at once.
func reset_droplet() -> void:
	_available = true
	_cooldown = 0.0
	_burst_time = -1.0
	_grow = 1.0
	if can_pop:
		_bead.visible = true
	for droplet: MeshInstance3D in _splash:
		droplet.visible = false
	_apply_size()
	set_process(false)


func _process(delta: float) -> void:
	if _burst_time >= 0.0:
		_burst_time += delta
		_pose_burst()
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_available = true
			if can_pop:
				_grow = 0.05
				_bead.visible = true
			condensed.emit()
	if _grow < 1.0:
		_grow = minf(_grow + delta / CONDENSE_TIME, 1.0)
		_apply_size()
	if _available and _burst_time < 0.0 and _grow >= 1.0:
		set_process(false)


func _pose_burst() -> void:
	var u: float = _burst_time / BURST_DURATION
	if u >= 1.0:
		_burst_time = -1.0
		for droplet: MeshInstance3D in _splash:
			droplet.visible = false
		return
	for i: int in _splash.size():
		var pos: Vector3 = _splash_dirs[i] * (drop_radius * 2.4 * u) + Vector3.DOWN * (drop_radius * 4.2 * u * u)
		_splash[i].transform = Transform3D(Basis.from_scale(Vector3.ONE * maxf(drop_radius * 0.24 * (1.0 - u), 0.01)), pos)


func _apply_size() -> void:
	# Surface tension: beads sit slightly flattened.
	var r: float = drop_radius * smoothstep(0.0, 1.0, _grow)
	_bead.transform = Transform3D(Basis.from_scale(Vector3(r, r * 0.88, r).maxf(0.01)), Vector3.ZERO)
	_shape.radius = drop_radius + 0.35


func _on_body_entered(body: Node3D) -> void:
	trigger_splash(body)
