class_name Sketchable
extends Node3D
## Anything the beetle can draw into the atlas by holding the pen nearby.

var title: String = ""
var note: String = ""
var survey_radius: float = 9.0
var hold_seconds: float = GameConfig.SURVEY_HOLD_SEC


func is_discovered() -> bool:
	return false


## False while hidden, fleeing or otherwise impossible to draw right now.
func is_sketchable() -> bool:
	return is_visible_in_tree()


func complete_discovery() -> void:
	pass
