extends SceneTree
## Headless vehicle dynamics test on a flat plane and a 10 % slope: 0-100, 100-0, settle, top gear, lateral g, hill hold.
var cars := ["sedan_s", "hatch", "sedan_m", "sedan_l", "suv"]
var c: Car
var ci := 0
var ph := 0
var t := 0.0
var p0 := Vector3.ZERO
var res := {}
var meta: Dictionary
var gmax := 0.0
var ay := []
var fail := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 120
	meta = FileAccess.open("res://world/index.var", FileAccess.READ).get_var().vehicles
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = WorldBoundaryShape3D.new()
	b.add_child(s)
	root.add_child(b)
	var sl := StaticBody3D.new()
	var s2 := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(400, 1, 40)
	s2.shape = bx
	sl.add_child(s2)
	sl.rotation.z = atan(0.10)
	sl.position = Vector3(0, 30, 3000)
	root.add_child(sl)
	next()
func next() -> void:
	c = Car.new()
	root.add_child(c)
	c.setup(cars[ci], meta)
	c.place(Vector3(0, 0.02, 0), 0)
	ph = 0
	t = 0.0
	res = {"car": cars[ci]}
func chk(n: String, v: float, lo: float, hi: float) -> void:
	res[n] = "%.2f%s" % [v, "" if v >= lo and v <= hi else " FAIL[%s..%s]" % [lo, hi]]
	if v < lo or v > hi:
		fail += 1
func _physics_process(dt: float) -> bool:
	t += dt
	var v: float = c.speed
	match ph:
		0:
			if t > 2.0:
				chk("ride_err_m", absf(c.global_position.y), 0.0, 0.03)
				chk("rest_v", c.linear_velocity.length(), 0.0, 1.9 if c.sp.auto else 0.05)
				ph = 1
				t = 0.0
		1:
			c.throttle = 1.0
			if v * 3.6 >= 100.0 or t > 40:
				chk("0-100_s", t, 9.0, 22.0)
				p0 = c.global_position
				c.throttle = 0.0
				c.brake = 1.0
				ph = 2
				t = 0.0
		2:
			if v < 0.2 or t > 15:
				chk("100-0_m", c.global_position.distance_to(p0), 36.0, 62.0)
				chk("brake_yaw_deg", absf(rad_to_deg(c.rotation.y)), 0.0, 4.0)
				c.brake = 0.0
				ph = 3
				t = 0.0
				ay = []
		3:
			c.throttle = clampf((16.7 - v) * 0.5, 0.0, 1.0)
			c.steer_in = 0.0 if t < 9.0 else 1.0
			if t > 11.0:
				ay.append(absf(c.angular_velocity.y * v) / 9.81)
			if t > 14.0:
				var m := 0.0
				for x in ay:
					m += x
				chk("lat_g", m / ay.size(), 0.55, 1.02)
				chk("roll_deg", absf(rad_to_deg(asin(c.global_basis.z.y))), 0.5, 9.0)
				c.steer_in = 0.0
				c.throttle = 0.0
				c.brake = 1.0
				c.place(Vector3(0, 30.55, 3000), 0)
				c.global_basis = Basis(Vector3(0, 0, 1), atan(0.10))
				c.global_position = Vector3(0, 30.56, 3000)
				ph = 4
				t = 0.0
		4:
			if t > 1.5 and t - dt <= 1.5:
				p0 = c.global_position
			if t > 6.0:
				chk("hill_creep_mm", c.global_position.distance_to(p0) * 1000.0, 0.0, 15.0)
				c.brake = 0.0
				c.throttle = 0.7
				ph = 5
				t = 0.0
		5:
			if t > 4.0:
				chk("hill_start_v", v, 2.0, 14.0)
				print(res)
				c.free()
				ci += 1
				if ci >= cars.size():
					print("physics failures: ", fail)
					quit(fail)
					return true
				next()
	return false
