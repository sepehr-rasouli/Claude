class_name FrameKeeper
extends Node
## Holds the chosen frame rate by lowering the 3D resolution a little when
## frames run late, and raising it again when there is room. The interface
## always stays sharp. Where even the lowest resolution is late, it asks the
## world to draw less, one step at a time.

## 1: shorter shadows. 2: fewer plants. 3: no smoothing and one shadow map.
signal relief_changed(level: int)

const LOWEST: float = 0.55
const STEP: float = 0.05
const CHECK_SECONDS: float = 1.0
## Good checks in a row before the picture is made sharper again.
const PATIENCE: int = 6
## Late checks at the lowest resolution before the world draws less.
const LATE_CHECKS: int = 3
const REST_SCALE: float = 0.5

var target_fps: int = 60
var adaptive: bool = true
## How much the world has been asked to hold back, 0 to 3.
var relief: int = 0
## Behind a full page nobody sees the garden well, so it is drawn small.
var resting: bool = false:
	set(value):
		if value != resting:
			resting = value
			_set_scale(_scale)

var _ceiling: float = 1.0
var _scale: float = 1.0
var _clock: float = 0.0
var _frames: int = 0
var _good: int = 0
var _late: int = 0
# Set after a raise had to be taken back, so the scale does not flicker.
var _settled: float = 1.0


func apply(render_scale: float, fps: int, automatic: bool) -> void:
	_ceiling = render_scale
	_settled = render_scale
	target_fps = fps
	adaptive = automatic
	relief = 0
	_late = 0
	Engine.max_fps = fps
	_set_scale(render_scale)


func get_scale() -> float:
	return _scale


func _process(delta: float) -> void:
	_clock += delta
	_frames += 1
	# A long gap is loading or a return from the background, not slow drawing.
	if delta > 0.25:
		_clock = 0.0
		_frames = 0
		return
	if _clock < CHECK_SECONDS:
		return
	var fps: float = float(_frames) / _clock
	_clock = 0.0
	_frames = 0
	if adaptive and not resting and DisplayServer.get_name() != "headless":
		judge(fps)


## One step of the controller, split out so tests can drive it.
func judge(fps: float) -> void:
	if fps < float(target_fps) * 0.90:
		_good = 0
		if _scale > LOWEST:
			_settled = minf(_settled, _scale - STEP)
			_set_scale(_scale - (STEP * 2.0 if fps < float(target_fps) * 0.7 else STEP))
		elif relief < 3:
			_late += 1
			if _late >= LATE_CHECKS:
				_late = 0
				relief += 1
				relief_changed.emit(relief)
		return
	_good += 1
	_late = 0
	if _good >= PATIENCE and _scale + STEP <= maxf(_settled, LOWEST) + 0.001:
		_good = 0
		_set_scale(_scale + STEP)
	elif _good >= PATIENCE * 10:
		# A minute of steady frames: try one step above the old limit.
		_good = 0
		_settled = minf(_settled + STEP, _ceiling)


func _set_scale(value: float) -> void:
	_scale = clampf(value, LOWEST, _ceiling)
	if is_inside_tree():
		get_viewport().scaling_3d_scale = minf(_scale, REST_SCALE) if resting else _scale
