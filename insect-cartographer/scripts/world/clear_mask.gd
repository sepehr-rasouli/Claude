class_name ClearMask
extends RefCounted
## Marks which ground scattered plants must leave free. Circles are painted
## into a grid once, so each lookup costs one array read however many there are.

const CELL: float = 1.5

var _side: int = 0
var _cells: PackedByteArray = PackedByteArray()


func _init(circles: Array[Vector3]) -> void:
	_side = ceili(2.0 * LandmarkData.WORLD_HALF / CELL)
	_cells.resize(_side * _side)
	for circle: Vector3 in circles:
		var reach: float = circle.z / CELL
		var center: Vector2 = (Vector2(circle.x, circle.y) + Vector2.ONE * LandmarkData.WORLD_HALF) / CELL
		for y: int in range(maxi(int(center.y - reach), 0), mini(int(center.y + reach) + 1, _side)):
			for x: int in range(maxi(int(center.x - reach), 0), mini(int(center.x + reach) + 1, _side)):
				if Vector2(float(x) + 0.5, float(y) + 0.5).distance_squared_to(center) < reach * reach:
					_cells[y * _side + x] = 1


func is_blocked(x: float, z: float) -> bool:
	var cx: int = clampi(int((x + LandmarkData.WORLD_HALF) / CELL), 0, _side - 1)
	var cz: int = clampi(int((z + LandmarkData.WORLD_HALF) / CELL), 0, _side - 1)
	return _cells[cz * _side + cx] == 1
