class_name LongEvening
extends Node3D
## The party at the end of the story: lights on a string, everybody in a ring,
## hopping to the beat, and a few words from those who have something to say.

signal spoke_up(id: String, text: String)
signal ended

const RADIUS: float = 23.0
const LINE_SECONDS: float = 4.4
const FIRST_LINE: float = 5.0
const BEAT: float = 0.62
const LIGHTS: int = 18

var _npcs: Dictionary[String, LawnNpc] = {}
var _sparkles: Sparkles
var _floor: Vector3 = Vector3.ZERO
var _homes: Dictionary[String, Transform3D] = {}
var _time: float = 0.0
var _said: int = 0
var _beats: int = 0
var _over: bool = false


func setup(npcs: Dictionary[String, LawnNpc], world: WorldRoot, sparkles: Sparkles) -> void:
	_npcs = npcs
	_sparkles = sparkles
	_floor = Vector3(LandmarkData.SPAWN.x, world.sample_height(LandmarkData.SPAWN.x, LandmarkData.SPAWN.y), LandmarkData.SPAWN.y)
	var ids: Array[String] = npcs.keys()
	for i: int in ids.size():
		var npc: LawnNpc = npcs[ids[i]]
		_homes[ids[i]] = npc.transform
		var angle: float = TAU * float(i) / float(ids.size())
		var out: float = RADIUS - 3.5 * float(i % 2)
		var x: float = _floor.x + cos(angle) * out
		var z: float = _floor.z + sin(angle) * out
		npc.place(Vector3(x, world.sample_height(x, z), z), _floor)
		npc.set_mark("")
		npc.set_process(true)
	_hang_lights(world)


func get_floor() -> Vector3:
	return _floor


func send_home() -> void:
	for id: String in _homes:
		_npcs[id].transform = _homes[id]


func _process(delta: float) -> void:
	if _over:
		return
	_time += delta
	if _time > float(_beats) * BEAT:
		var i: int = 0
		for id: String in _npcs:
			if (i + _beats) % 2 == 0:
				_npcs[id].cheer()
			i += 1
		_beats += 1
		if _beats % 4 == 0:
			var angle: float = float(_beats) * 1.9
			_sparkles.burst(_floor + Vector3(cos(angle) * 15.0, 12.0, sin(angle) * 15.0), GameDirector.CONFETTI, 30, 26.0)
	if _time < FIRST_LINE + LINE_SECONDS * float(_said):
		return
	if _said >= HideData.EVENING.size():
		_over = true
		ended.emit()
		return
	var line: Array = HideData.EVENING[_said]
	_npcs[line[0]].emote("\u266a", Color("ffd766"), 3.0)
	spoke_up.emit(line[0], line[1])
	_said += 1


# Paper lanterns on one long loop of silk, held up by grass stalks.
func _hang_lights(world: WorldRoot) -> void:
	var still: MeshUtils.Soup = MeshUtils.Soup.new()
	var lit: MeshUtils.Soup = MeshUtils.Soup.new()
	var tops: PackedVector3Array = PackedVector3Array()
	for i: int in LIGHTS:
		var angle: float = TAU * (float(i) + 0.5) / float(LIGHTS)
		var x: float = _floor.x + cos(angle) * (RADIUS + 5.0)
		var z: float = _floor.z + sin(angle) * (RADIUS + 5.0)
		var foot: Vector3 = Vector3(x, world.sample_height(x, z) - 0.4, z)
		var top: Vector3 = Vector3(x, foot.y + 15.0 + 1.5 * float(i % 2), z)
		MeshUtils.add_tube(still, PackedVector3Array([foot, foot.lerp(top, 0.5) + Vector3(0.4, 0.0, 0.3), top]), PackedFloat32Array([0.5, 0.35, 0.2]), 6, Color("4f7a34"), Color("8fb85a"))
		tops.append(top)
	for i: int in LIGHTS:
		var from: Vector3 = tops[i]
		var to: Vector3 = tops[(i + 1) % LIGHTS]
		var low: Vector3 = from.lerp(to, 0.5) + Vector3.DOWN * 2.2
		MeshUtils.add_tube(still, PackedVector3Array([from, from.lerp(low, 0.5) + Vector3.DOWN * 0.5, low, low.lerp(to, 0.5) + Vector3.DOWN * 0.5, to]), PackedFloat32Array([0.07, 0.07, 0.07, 0.07, 0.07]), 4, Color("f0e8d8"), Color("f0e8d8"))
		var tint: Color = GameDirector.CONFETTI[i % GameDirector.CONFETTI.size()]
		CreatureMeshes.ball(lit, low + Vector3.DOWN * 1.5, Vector3(1.2, 1.5, 1.2), tint.lightened(0.45), 10, 7, tint)
	MeshUtils.add_mesh_instance(self, still.to_mesh(), CreatureMeshes.body_material(), "Strings").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MeshUtils.add_mesh_instance(self, lit.to_mesh(), CreatureMeshes.glow_material(), "Lanterns").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color("ffd08a")
	glow.omni_range = 60.0
	glow.light_energy = 7.0
	glow.position = _floor + Vector3.UP * 16.0
	add_child(glow)
