class_name HerbariumMap
extends CanvasLayer
## The atlas page: fog of war, inked contours, landmark stamps, silk lines and
## the beetle's position.

signal closed
signal travel_requested(id: String)

enum StampKind { CAMP_MOSS, BOTTLE_CAP, DEW_CISTERN, THISTLE_SPIRE, BARK_ARCH, SILK_ANCHOR, CURIO_SPECIMEN, LILY_PAD, MUSHROOM, BRICK, STRAWBERRY, ANT_HILL, GLASS_JAR }

const FOG_RES: int = 96
## Saves from the smaller lawn hold a 64 by 64 page.
const OLD_FOG_RES: int = 64
const CONTOUR_LEVELS: int = 14

## Shown instead of the travel button while a lift is not possible.
var travel_note: String = ""

var _picked: String = ""
var _root: Control
var _paper: ColorRect
var _page: Control
var _legend: VBoxContainer
var _progress: Label
var _min: Vector2 = Vector2.ONE * -LandmarkData.WORLD_HALF
var _max: Vector2 = Vector2.ONE * LandmarkData.WORLD_HALF
var _contours: Array[PackedVector2Array] = []
var _beacons: Array[LandmarkBeacon] = []
var _lines: Array[SilkLine] = []
var _marks: Array[Dictionary] = []
var _fog: PackedByteArray = PackedByteArray()
var _fog_image: Image
var _fog_texture: ImageTexture
var _fog_dirty: bool = true
var _player_pos: Vector3 = Vector3.ZERO
var _player_fwd: Vector3 = Vector3.FORWARD


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fog.resize(FOG_RES * FOG_RES)
	_fog_image = Image.create_empty(FOG_RES, FOG_RES, false, Image.FORMAT_RGBA8)
	_fog_texture = ImageTexture.create_from_image(_fog_image)
	_build_ui()
	visible = false


# --- Marching squares ------------------------------------------------------

## Contour segments of `grid` at height `iso`, as point pairs in grid units.
## Corner bits: 1 top-left, 2 top-right, 4 bottom-right, 8 bottom-left.
static func compute_marching_squares(grid: PackedFloat32Array, w: int, h: int, iso: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	if w < 2 or h < 2 or grid.size() < w * h:
		return out
	for y: int in h - 1:
		for x: int in w - 1:
			var tl: float = grid[y * w + x]
			var tr: float = grid[y * w + x + 1]
			var br: float = grid[(y + 1) * w + x + 1]
			var bl: float = grid[(y + 1) * w + x]
			var mask: int = int(tl >= iso) | (int(tr >= iso) << 1) | (int(br >= iso) << 2) | (int(bl >= iso) << 3)
			if mask == 0 or mask == 15:
				continue
			var top: Vector2 = Vector2(float(x) + _cross(tl, tr, iso), float(y))
			var right: Vector2 = Vector2(float(x + 1), float(y) + _cross(tr, br, iso))
			var bottom: Vector2 = Vector2(float(x) + _cross(bl, br, iso), float(y + 1))
			var left: Vector2 = Vector2(float(x), float(y) + _cross(tl, bl, iso))
			var center_high: bool = (tl + tr + br + bl) * 0.25 >= iso
			match mask:
				1, 14:
					out.append_array([left, top])
				2, 13:
					out.append_array([top, right])
				3, 12:
					out.append_array([left, right])
				4, 11:
					out.append_array([right, bottom])
				6, 9:
					out.append_array([top, bottom])
				7, 8:
					out.append_array([left, bottom])
				5:
					# Top-left and bottom-right are high.
					if center_high:
						out.append_array([top, right, left, bottom])
					else:
						out.append_array([left, top, right, bottom])
				10:
					# Top-right and bottom-left are high.
					if center_high:
						out.append_array([left, top, right, bottom])
					else:
						out.append_array([top, right, left, bottom])
	return out


static func _cross(a: float, b: float, iso: float) -> float:
	return 0.5 if is_equal_approx(a, b) else clampf((iso - a) / (b - a), 0.0, 1.0)


static func resolve_stamp_kind(kind: String) -> StampKind:
	match kind:
		"camp_moss":
			return StampKind.CAMP_MOSS
		"bottle_cap":
			return StampKind.BOTTLE_CAP
		"dew_cistern":
			return StampKind.DEW_CISTERN
		"thistle_spire":
			return StampKind.THISTLE_SPIRE
		"bark_arch":
			return StampKind.BARK_ARCH
		"silk_anchor":
			return StampKind.SILK_ANCHOR
		"curio":
			return StampKind.CURIO_SPECIMEN
		"lily_pad":
			return StampKind.LILY_PAD
		"mushroom":
			return StampKind.MUSHROOM
		"brick":
			return StampKind.BRICK
		"strawberry":
			return StampKind.STRAWBERRY
		"ant_hill":
			return StampKind.ANT_HILL
		"glass_jar":
			return StampKind.GLASS_JAR
	push_warning("HerbariumMap: unknown stamp kind '%s'" % kind)
	return StampKind.CAMP_MOSS


# --- Data ------------------------------------------------------------------

func set_world_bounds(min_v2: Vector2, max_v2: Vector2) -> void:
	_min = min_v2
	_max = max_v2


## `grid` is row-major, x then z, covering the world bounds edge to edge.
func set_elevation_field(grid: PackedFloat32Array, w: int, h: int) -> void:
	_contours.clear()
	if grid.size() < w * h or w < 2 or h < 2:
		return
	var low: float = INF
	var high: float = -INF
	for value: float in grid:
		low = minf(low, value)
		high = maxf(high, value)
	var to_unit: Vector2 = Vector2.ONE / Vector2(float(w - 1), float(h - 1))
	for i: int in CONTOUR_LEVELS:
		var iso: float = lerpf(low, high, (float(i) + 0.5) / float(CONTOUR_LEVELS))
		var points: PackedVector2Array = compute_marching_squares(grid, w, h, iso)
		for p: int in points.size():
			points[p] = points[p] * to_unit
		_contours.append(points)


func set_landmarks(beacons: Array[LandmarkBeacon]) -> void:
	_beacons = beacons
	_refresh_legend()


func set_silk_lines(lines: Array[SilkLine]) -> void:
	_lines = lines


## People and other pins: {"pos": Vector2, "color": Color, "text": String}.
func set_marks(marks: Array[Dictionary]) -> void:
	_marks = marks


func record_explored(pos: Vector3, radius: float) -> void:
	var size: Vector2 = _max - _min
	var cell: Vector2 = size / float(FOG_RES)
	var center: Vector2 = (Vector2(pos.x, pos.z) - _min) / cell
	var reach: Vector2 = Vector2.ONE * radius / cell
	for y: int in range(maxi(floori(center.y - reach.y), 0), mini(ceili(center.y + reach.y), FOG_RES - 1) + 1):
		for x: int in range(maxi(floori(center.x - reach.x), 0), mini(ceili(center.x + reach.x), FOG_RES - 1) + 1):
			var d: Vector2 = (Vector2(float(x) + 0.5, float(y) + 0.5) - center) / reach
			if d.length_squared() <= 1.0 and _fog[y * FOG_RES + x] == 0:
				_fog[y * FOG_RES + x] = 1
				_fog_dirty = true


func is_explored(pos: Vector2) -> bool:
	var cell: Vector2 = (pos - _min) / (_max - _min) * float(FOG_RES)
	var x: int = clampi(int(cell.x), 0, FOG_RES - 1)
	var y: int = clampi(int(cell.y), 0, FOG_RES - 1)
	return _fog[y * FOG_RES + x] == 1


func get_explored_share() -> float:
	return float(_fog.count(1)) / float(_fog.size())


## Explored cells packed one bit each, as base64.
func export_explored() -> String:
	var bits: PackedByteArray = PackedByteArray()
	bits.resize(_fog.size() / 8)
	for i: int in _fog.size():
		if _fog[i] == 1:
			bits[i >> 3] |= 1 << (i & 7)
	return Marshalls.raw_to_base64(bits)


func import_explored(encoded: String) -> void:
	_fog.fill(0)
	_fog_dirty = true
	if encoded.is_empty():
		return
	var bits: PackedByteArray = Marshalls.base64_to_raw(encoded)
	if bits.size() * 8 == OLD_FOG_RES * OLD_FOG_RES:
		_import_old_page(bits)
	if bits.size() * 8 != _fog.size():
		return
	for i: int in _fog.size():
		_fog[i] = (bits[i >> 3] >> (i & 7)) & 1


static func is_old_page(encoded: String) -> bool:
	return not encoded.is_empty() and Marshalls.base64_to_raw(encoded).size() * 8 == OLD_FOG_RES * OLD_FOG_RES


# The old page covered only the inner lawn, so each new cell looks up the old
# cell that lay at the same place.
func _import_old_page(bits: PackedByteArray) -> void:
	var cell: Vector2 = (_max - _min) / float(FOG_RES)
	for i: int in _fog.size():
		var at: Vector2 = _min + (Vector2(float(i % FOG_RES), float(i / FOG_RES)) + Vector2.ONE * 0.5) * cell
		if maxf(absf(at.x), absf(at.y)) >= LandmarkData.OLD_HALF:
			continue
		var old: Vector2i = Vector2i((at / LandmarkData.OLD_HALF * 0.5 + Vector2.ONE * 0.5) * float(OLD_FOG_RES))
		var bit: int = old.y * OLD_FOG_RES + old.x
		_fog[i] = (bits[bit >> 3] >> (bit & 7)) & 1


func update_player_marker(pos: Vector3, fwd: Vector3) -> void:
	_player_pos = pos
	if Vector2(fwd.x, fwd.z).length_squared() > 0.01:
		_player_fwd = fwd


# --- Opening ---------------------------------------------------------------

func open_map() -> void:
	if visible:
		return
	_refresh_legend()
	_refresh_fog()
	visible = true
	ProceduralAudio.play_sfx("map_open", 1.0, -8.0)
	_page.queue_redraw()


func close_map() -> void:
	if not visible:
		return
	visible = false
	ProceduralAudio.play_sfx("map_open", 1.25, -11.0)
	closed.emit()


func is_map_open() -> bool:
	return visible


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.13, 0.10, 0.06, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_paper = ColorRect.new()
	_paper.color = UiKit.PAPER
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/parchment_map.gdshader"):
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = load("res://shaders/parchment_map.gdshader") as Shader
		_paper.material = material
	_root.add_child(_paper)
	_page = Control.new()
	_page.gui_input.connect(_on_page_input)
	_page.draw.connect(_draw_page)
	_root.add_child(_page)
	_legend = VBoxContainer.new()
	_legend.add_theme_constant_override(&"separation", 9)
	_root.add_child(_legend)
	_root.resized.connect(_layout)
	_layout()


func _layout() -> void:
	var margins: Vector4 = UiKit.safe_margins(get_viewport())
	var size: Vector2 = _root.size - Vector2(margins.x + margins.z, margins.y + margins.w)
	var side: float = minf(size.y - 56.0, size.x - 420.0)
	var total: float = side + 24.0 + 340.0
	var origin: Vector2 = Vector2(margins.x + (size.x - total) * 0.5, margins.y + (size.y - side) * 0.5)
	_paper.position = origin - Vector2(14.0, 14.0)
	_paper.size = Vector2(total + 28.0, side + 28.0)
	_page.position = origin + Vector2(8.0, 8.0)
	_page.size = Vector2(side - 16.0, side - 16.0)
	_legend.position = origin + Vector2(side + 24.0, 6.0)
	_legend.size = Vector2(330.0, side - 12.0)
	_page.queue_redraw()


func _refresh_legend() -> void:
	for child: Node in _legend.get_children():
		_legend.remove_child(child)
		child.queue_free()
	_legend.add_child(UiKit.heading("Herbarium Atlas", 30))
	var found: int = 0
	for beacon: LandmarkBeacon in _beacons:
		if beacon.is_discovered():
			found += 1
	_progress = Label.new()
	_progress.text = "%d of %d charted, %d%% explored" % [found, _beacons.size(), int(get_explored_share() * 100.0)]
	_progress.add_theme_color_override(&"font_color", UiKit.INK_SOFT)
	_legend.add_child(_progress)
	_add_picked()
	var names: GridContainer = GridContainer.new()
	names.columns = 2
	names.add_theme_constant_override(&"h_separation", 10)
	names.add_theme_constant_override(&"v_separation", 3)
	_legend.add_child(names)
	for beacon: LandmarkBeacon in _beacons:
		var known: bool = beacon.is_discovered()
		var title: Label = Label.new()
		title.text = beacon.title if known else "Uncharted"
		title.custom_minimum_size.x = 158.0
		title.clip_text = true
		title.add_theme_font_size_override(&"font_size", 16)
		title.add_theme_color_override(&"font_color", UiKit.INK if known else Color(UiKit.INK_SOFT, 0.6))
		names.add_child(title)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_legend.add_child(spacer)
	var button: Button = Button.new()
	button.text = "Fold the map"
	button.custom_minimum_size.y = 52.0
	button.pressed.connect(close_map)
	_legend.add_child(button)


# The place the player tapped, with its note and a way to get there.
func _add_picked() -> void:
	var beacon: LandmarkBeacon = null
	for other: LandmarkBeacon in _beacons:
		if other.beacon_id == _picked and other.is_discovered():
			beacon = other
	var title: Label = UiKit.heading(beacon.title if beacon != null else "Tap a stamp", 24)
	_legend.add_child(title)
	var note: Label = Label.new()
	note.text = beacon.note if beacon != null else "Charted places tell their story here."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 320.0
	note.add_theme_font_size_override(&"font_size", 17)
	note.add_theme_color_override(&"font_color", UiKit.INK_SOFT)
	_legend.add_child(note)
	if beacon == null:
		return
	if travel_note.is_empty():
		var fly: Button = Button.new()
		fly.text = "Fly there with Marigold"
		fly.custom_minimum_size.y = 52.0
		fly.pressed.connect(func() -> void: travel_requested.emit(_picked))
		_legend.add_child(fly)
		return
	var reason: Label = note.duplicate() as Label
	reason.text = travel_note
	reason.add_theme_color_override(&"font_color", UiKit.RUST)
	_legend.add_child(reason)


func _on_page_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		pick_at(click.position)


## Selects the charted stamp nearest to a point on the page.
func pick_at(at: Vector2) -> void:
	var best: float = 44.0
	var found: String = ""
	for beacon: LandmarkBeacon in _beacons:
		var gap: float = at.distance_to(_to_page(beacon.get_map_entry()["pos"]))
		if beacon.is_discovered() and gap < best:
			best = gap
			found = beacon.beacon_id
	if found.is_empty():
		return
	_picked = found
	ProceduralAudio.play_sfx("ui_tick", 1.0, -10.0)
	_refresh_legend()
	_page.queue_redraw()


func _refresh_fog() -> void:
	if not _fog_dirty:
		return
	_fog_dirty = false
	for y: int in FOG_RES:
		for x: int in FOG_RES:
			_fog_image.set_pixel(x, y, Color(0.80, 0.70, 0.49, 0.0 if _fog[y * FOG_RES + x] == 1 else 0.93))
	_fog_texture.update(_fog_image)


func _to_page(world: Vector2) -> Vector2:
	return (world - _min) / (_max - _min) * _page.size


func _draw_page() -> void:
	for i: int in _contours.size():
		var heavy: bool = i % 3 == 1
		var points: PackedVector2Array = _contours[i].duplicate()
		if points.size() < 2:
			continue
		for p: int in points.size():
			points[p] *= _page.size
		_page.draw_multiline(points, Color(UiKit.INK_SOFT, 0.8 if heavy else 0.5), 2.2 if heavy else 1.3)
	_page.draw_texture_rect(_fog_texture, Rect2(Vector2.ZERO, _page.size), false)
	for line: SilkLine in _lines:
		if not is_instance_valid(line):
			continue
		var a: Vector2 = _to_page(Vector2(line.anchor_a.x, line.anchor_a.z))
		var b: Vector2 = _to_page(Vector2(line.anchor_b.x, line.anchor_b.z))
		_page.draw_line(a, b, UiKit.CREAM, 5.0, true)
		_page.draw_line(a, b, Color("6f6a9c"), 2.0, true)
		_page.draw_circle(a, 3.0, Color("6f6a9c"))
		_page.draw_circle(b, 3.0, Color("6f6a9c"))
	for beacon: LandmarkBeacon in _beacons:
		var entry: Dictionary = beacon.get_map_entry()
		var at: Vector2 = _to_page(entry["pos"])
		if entry["found"]:
			_draw_stamp(resolve_stamp_kind(entry["kind"]), at, 14.0)
			if beacon.beacon_id == _picked:
				_page.draw_arc(at, 25.0, 0.0, TAU, 40, UiKit.RUST, 3.5, true)
		elif is_explored(entry["pos"]):
			_page.draw_arc(at, 13.0, 0.0, TAU, 24, Color(UiKit.RUST, 0.8), 2.0, true)
			_page.draw_string(UiKit.serif(), at + Vector2(-5.0, 7.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.RUST)
	for mark: Dictionary in _marks:
		_draw_mark(mark)
	_draw_player()
	_draw_compass(Vector2(_page.size.x - 40.0, 44.0))
	_page.draw_rect(Rect2(Vector2.ZERO, _page.size), UiKit.INK_SOFT, false, 2.0)


func _draw_mark(mark: Dictionary) -> void:
	var at: Vector2 = _to_page(mark["pos"])
	var tint: Color = mark["color"]
	_page.draw_circle(at, 7.0, UiKit.CREAM)
	_page.draw_circle(at, 5.0, tint)
	if not str(mark["text"]).is_empty():
		_page.draw_string(UiKit.serif(), at + Vector2(9.0, 5.0), mark["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.INK)


func _draw_player() -> void:
	var at: Vector2 = _to_page(Vector2(_player_pos.x, _player_pos.z))
	var fwd: Vector2 = Vector2(_player_fwd.x, _player_fwd.z).normalized()
	var side: Vector2 = fwd.orthogonal()
	var arrow: PackedVector2Array = PackedVector2Array([at + fwd * 15.0, at - fwd * 9.0 + side * 9.0, at - fwd * 4.0, at - fwd * 9.0 - side * 9.0])
	_page.draw_colored_polygon(arrow, UiKit.RUST)
	arrow.append(arrow[0])
	_page.draw_polyline(arrow, UiKit.CREAM, 2.0, true)


func _draw_compass(at: Vector2) -> void:
	_page.draw_arc(at, 19.0, 0.0, TAU, 32, UiKit.INK_SOFT, 1.5, true)
	_page.draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -17.0), at + Vector2(5.0, 0.0), at + Vector2(-5.0, 0.0)]), UiKit.INK)
	_page.draw_polyline(PackedVector2Array([at + Vector2(-5.0, 0.0), at + Vector2(0.0, 17.0), at + Vector2(5.0, 0.0)]), UiKit.INK, 1.5, true)
	_page.draw_string(UiKit.serif(), at + Vector2(-6.0, -23.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.INK)


func _draw_stamp(kind: StampKind, at: Vector2, r: float) -> void:
	var ink: Color = UiKit.MOSS.darkened(0.15)
	_page.draw_circle(at, r + 6.0, Color(UiKit.PAPER, 0.92))
	_page.draw_arc(at, r + 6.0, 0.0, TAU, 36, ink, 2.0, true)
	match kind:
		StampKind.CAMP_MOSS:
			_page.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.8, r * 0.6), at + Vector2(0.0, -r * 0.8), at + Vector2(r * 0.8, r * 0.6)]), ink)
			_page.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.22, r * 0.6), at + Vector2(0.0, r * 0.0), at + Vector2(r * 0.22, r * 0.6)]), UiKit.PAPER)
		StampKind.BOTTLE_CAP:
			_page.draw_circle(at, r * 0.55, ink)
			for i: int in 12:
				_page.draw_circle(at + Vector2.from_angle(TAU * float(i) / 12.0) * r * 0.75, r * 0.15, ink)
		StampKind.DEW_CISTERN:
			_page.draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -r * 0.95), at + Vector2(r * 0.52, r * 0.2), at + Vector2(-r * 0.52, r * 0.2)]), ink)
			_page.draw_circle(at + Vector2(0.0, r * 0.28), r * 0.56, ink)
		StampKind.THISTLE_SPIRE:
			_page.draw_line(at + Vector2(0.0, r * 0.95), at, ink, 3.0, true)
			for i: int in 7:
				_page.draw_line(at, at + Vector2.from_angle(-PI * (0.12 + 0.76 * float(i) / 6.0)) * r * 0.95, ink, 2.5, true)
		StampKind.BARK_ARCH:
			_page.draw_arc(at + Vector2(0.0, r * 0.5), r * 0.75, PI, TAU, 20, ink, 5.5, true)
		StampKind.SILK_ANCHOR:
			for side: float in [-1.0, 1.0]:
				_page.draw_line(at + Vector2(side * r * 0.7, -r * 0.6), at + Vector2(side * r * 0.7, r * 0.75), ink, 4.0, true)
			_page.draw_arc(at + Vector2(0.0, -r * 1.1), r * 0.92, PI * 0.22, PI * 0.78, 14, ink, 1.8, true)
		StampKind.CURIO_SPECIMEN:
			var wing: PackedVector2Array = PackedVector2Array()
			for i: int in 15:
				var u: float = float(i) / 14.0
				wing.append(at + Vector2(r * 0.72 * sin(u * PI) - r * 0.3, lerpf(-r * 0.9, r * 0.9, u)))
			_page.draw_colored_polygon(wing, ink)
		StampKind.LILY_PAD:
			var leaf: PackedVector2Array = PackedVector2Array([at])
			for i: int in 21:
				leaf.append(at + Vector2.from_angle(0.35 + (TAU - 0.7) * float(i) / 20.0) * r * 0.85)
			_page.draw_colored_polygon(leaf, ink)
		StampKind.MUSHROOM:
			var cap: PackedVector2Array = PackedVector2Array()
			for i: int in 13:
				cap.append(at + Vector2.from_angle(PI + PI * float(i) / 12.0) * r * 0.9)
			_page.draw_colored_polygon(cap, ink)
			_page.draw_line(at, at + Vector2(0.0, r * 0.9), ink, 5.0, true)
		StampKind.BRICK:
			for row: int in 3:
				var shift: float = r * 0.3 * float(row % 2)
				for col: int in 2:
					_page.draw_rect(Rect2(at + Vector2(-r * 0.95 + shift + r * 0.85 * float(col), -r * 0.8 + r * 0.55 * float(row)), Vector2(r * 0.75, r * 0.44)), ink)
		StampKind.STRAWBERRY:
			_page.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.75, -r * 0.35), at + Vector2(r * 0.75, -r * 0.35), at + Vector2(r * 0.45, r * 0.45), at + Vector2(0.0, r), at + Vector2(-r * 0.45, r * 0.45)]), ink)
			for i: int in 3:
				_page.draw_line(at + Vector2(0.0, -r * 0.35), at + Vector2(r * 0.5 * float(i - 1), -r * 0.95), ink, 3.0, true)
		StampKind.ANT_HILL:
			_page.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, r * 0.7), at + Vector2(-r * 0.25, -r * 0.6), at + Vector2(r * 0.25, -r * 0.6), at + Vector2(r, r * 0.7)]), ink)
			_page.draw_circle(at + Vector2(0.0, r * 0.2), r * 0.22, UiKit.PAPER)
		StampKind.GLASS_JAR:
			_page.draw_rect(Rect2(at + Vector2(-r * 0.9, -r * 0.5), Vector2(r * 1.3, r)), ink, false, 2.5)
			_page.draw_rect(Rect2(at + Vector2(r * 0.4, -r * 0.35), Vector2(r * 0.45, r * 0.7)), ink)
