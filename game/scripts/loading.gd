extends Control
var p := 0.1
var f: Font = load("res://fonts/Vazirmatn-Bold.ttf")
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func _process(_d: float) -> void:
	queue_redraw()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.065, 0.085))
	var c := size * 0.5
	draw_string(f, c + Vector2(-300, -30), "تهران‌گردی", HORIZONTAL_ALIGNMENT_CENTER, 600, 74, Color(0.95, 0.93, 0.88))
	draw_string(f, c + Vector2(-300, 14), "TEHRAN DRIVE", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, Color(0.18, 0.72, 0.74))
	draw_rect(Rect2(c + Vector2(-160, 60), Vector2(320, 5)), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(c + Vector2(-160, 60), Vector2(320 * p, 5)), Color(0.18, 0.72, 0.74))
	draw_string(f, Vector2(0, size.y - 24), "Map data © OpenStreetMap contributors · Elevation: Copernicus DEM GLO-30", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(1, 1, 1, 0.5))
