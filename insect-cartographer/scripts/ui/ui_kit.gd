class_name UiKit
extends RefCounted
## Shared inks, paper and type for every panel.

const INK: Color = Color("3a2f24")
const INK_SOFT: Color = Color("6e5b45")
const PAPER: Color = Color("f0e4c6")
const PAPER_DARK: Color = Color("dfcda2")
const BRASS: Color = Color("b98a35")
const MOSS: Color = Color("4d6e3f")
const CREAM: Color = Color("fff7e2")
const RUST: Color = Color("b5532f")

static var _serif: Font
static var _theme: Theme


static func serif() -> Font:
	if _serif == null:
		var font: SystemFont = SystemFont.new()
		font.font_names = PackedStringArray(["Noto Serif", "Georgia", "DejaVu Serif", "serif"])
		_serif = font
	return _serif


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var out: Theme = Theme.new()
	out.default_font_size = 20
	for type: String in ["Label", "CheckButton", "OptionButton", "Button"]:
		out.set_color(&"font_color", type, INK)
	for type: String in ["CheckButton", "OptionButton", "Button"]:
		for state: String in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			out.set_color(StringName(state), type, INK)
	for type: String in ["Button", "OptionButton"]:
		out.set_stylebox(&"normal", type, _box(PAPER_DARK, 10, 1, INK_SOFT))
		out.set_stylebox(&"hover", type, _box(PAPER_DARK.lightened(0.25), 10, 1, INK_SOFT))
		out.set_stylebox(&"pressed", type, _box(BRASS.lightened(0.3), 10, 1, INK))
		out.set_stylebox(&"focus", type, _box(Color(0, 0, 0, 0), 10, 3, BRASS))
		out.set_stylebox(&"disabled", type, _box(PAPER.lightened(0.35), 10, 1, Color(INK_SOFT, 0.4)))
		out.set_color(&"font_disabled_color", type, INK_SOFT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		out.set_stylebox(StringName(state), "CheckButton", _box(Color(0, 0, 0, 0), 10, 0, INK))
	out.set_stylebox(&"focus", "CheckButton", _box(Color(0, 0, 0, 0), 10, 3, BRASS))
	out.set_stylebox(&"panel", "PanelContainer", panel_box())
	var popup: StyleBoxFlat = _box(PAPER, 8, 1, INK_SOFT)
	out.set_stylebox(&"panel", "PopupMenu", popup)
	out.set_stylebox(&"hover", "PopupMenu", _box(PAPER_DARK, 6, 0, INK))
	out.set_color(&"font_color", "PopupMenu", INK)
	out.set_color(&"font_hover_color", "PopupMenu", INK)
	out.set_constant(&"v_separation", "PopupMenu", 14)
	var groove: StyleBoxFlat = _box(PAPER_DARK.darkened(0.12), 5, 0, INK)
	groove.content_margin_top = 5.0
	groove.content_margin_bottom = 5.0
	var fill: StyleBoxFlat = _box(BRASS, 5, 0, INK)
	fill.content_margin_top = 5.0
	fill.content_margin_bottom = 5.0
	out.set_stylebox(&"slider", "HSlider", groove)
	out.set_stylebox(&"grabber_area", "HSlider", fill)
	out.set_stylebox(&"grabber_area_highlight", "HSlider", fill)
	_theme = out
	return out


static func panel_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _box(PAPER, 16, 2, BRASS)
	box.content_margin_left = 28.0
	box.content_margin_right = 28.0
	box.content_margin_top = 22.0
	box.content_margin_bottom = 22.0
	box.shadow_color = Color(0.1, 0.07, 0.03, 0.35)
	box.shadow_size = 18
	return box


static func heading(text: String, size: int) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override(&"font", serif())
	label.add_theme_font_size_override(&"font_size", size)
	return label


## Screen insets for notches and rounded corners, in canvas units.
static func safe_margins(viewport: Viewport) -> Vector4:
	var window: Vector2 = Vector2(DisplayServer.window_get_size())
	if not OS.has_feature("mobile") or window.x <= 0.0 or window.y <= 0.0:
		return Vector4.ZERO
	var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	var to_canvas: float = viewport.get_visible_rect().size.x / window.x
	return Vector4(
		maxf(safe.position.x, 0.0), maxf(safe.position.y, 0.0),
		maxf(window.x - safe.end.x, 0.0), maxf(window.y - safe.end.y, 0.0)
	) * to_canvas


static func _box(color: Color, radius: int, border: int, border_color: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_border_width_all(border)
	box.border_color = border_color
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	return box
