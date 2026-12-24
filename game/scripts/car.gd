class_name Car extends RigidBody3D
## Player vehicle. Four independent wheels: spring/damper/anti-roll, combined-slip tyre model, wheel spin state,
## torque curve through a converter and stepped gearbox, open differential, ABS and optional traction control.
## Runs in the fixed 120 Hz physics step, so behaviour does not depend on the rendering rate. Local +X is forward, +Z right.
const SPEC := {
	"sedan_s": {"fa": "نسیم", "en": "Nasim", "mass": 930.0, "cg": 0.50, "wf": 0.60, "tq": 103.0, "pk": 2800.0, "red": 5800.0, "idle": 850.0, "gears": [3.45, 1.95, 1.28, 0.97, 0.80], "fd": 3.78, "rev": 3.4, "auto": false, "drive": 0, "mu": 0.86, "k": 1.35, "c": 0.26, "arb": 6500.0, "brake": 2050.0, "cda": 0.66, "inertia": 0.13, "snd": 0},
	"hatch": {"fa": "چابک", "en": "Chabok", "mass": 1030.0, "cg": 0.50, "wf": 0.62, "tq": 142.0, "pk": 4000.0, "red": 6300.0, "idle": 800.0, "gears": [3.42, 1.95, 1.36, 1.05, 0.85], "fd": 3.94, "rev": 3.58, "auto": false, "drive": 0, "mu": 0.98, "k": 1.75, "c": 0.33, "arb": 13000.0, "brake": 2700.0, "cda": 0.64, "inertia": 0.12, "snd": 1},
	"sedan_m": {"fa": "پارسا", "en": "Parsa", "mass": 1130.0, "cg": 0.51, "wf": 0.60, "tq": 153.0, "pk": 3000.0, "red": 6100.0, "idle": 800.0, "gears": [3.45, 1.87, 1.28, 0.97, 0.76], "fd": 4.06, "rev": 3.33, "auto": false, "drive": 0, "mu": 0.93, "k": 1.50, "c": 0.31, "arb": 11000.0, "brake": 2650.0, "cda": 0.63, "inertia": 0.14, "snd": 1},
	"sedan_l": {"fa": "سپهر", "en": "Sepehr", "mass": 1220.0, "cg": 0.53, "wf": 0.61, "tq": 155.0, "pk": 4250.0, "red": 6200.0, "idle": 780.0, "gears": [2.72, 1.50, 1.0, 0.71], "fd": 4.32, "rev": 2.45, "auto": true, "drive": 0, "mu": 0.93, "k": 1.42, "c": 0.29, "arb": 10500.0, "brake": 2800.0, "cda": 0.69, "inertia": 0.15, "snd": 1},
	"suv": {"fa": "البرز", "en": "Alborz", "mass": 1560.0, "cg": 0.68, "wf": 0.58, "tq": 210.0, "pk": 2200.0, "red": 6000.0, "idle": 750.0, "gears": [4.15, 2.37, 1.56, 1.16, 0.86, 0.69], "fd": 3.65, "rev": 3.4, "auto": true, "drive": 0, "mu": 0.95, "k": 1.40, "c": 0.30, "arb": 15000.0, "brake": 3700.0, "cda": 0.92, "inertia": 0.17, "snd": 2}}
var kind := "sedan_l"
var sp: Dictionary
var geo: Dictionary
var paint := Color(0.78, 0.78, 0.76)
# input: throttle, brake 0..1, steer -1..1 (right +), handbrake
var throttle := 0.0
var brake := 0.0
var steer_in := 0.0
var hand := false
var steer := 0.0
var steer_lim := 0.6
var glare := 1.0
var ath := 0.0
var since := 9.0
var abs_on := true
var tcs_on := true
var assist := true
var manual := false
var gear := 1
var rpm := 800.0
var shift_t := 0.0
var fuel := 40.0
var temp := 40.0
var engine_on := true
var odo := 0.0
var abs_active := false
var slip_max := 0.0
var surf_wet := 0.0
var load_f := 0.0
var lights := 0
var ind := 0
var horn := false
var wiper := false
var window_open := false
var dirt := 0.2
var damage := 0.0
var impact := 0.0
var in_tunnel := false
var W := []
var body: MeshInstance3D
var glass: MeshInstance3D
var cabin: MeshInstance3D
var wheel_node: MeshInstance3D
var bmat: ShaderMaterial
var gmat: ShaderMaterial
var cmat: ShaderMaterial
var spots := []
var blob: MeshInstance3D
var beam: MeshInstance3D
var gauges: SubViewport
var wip := []
var wip_a := 0.0
var last_v := Vector3.ZERO
var air := 0.0
var speed: float:
	get:
		return linear_velocity.dot(global_basis.x)
func setup(k: String, meta: Dictionary) -> void:
	kind = k
	sp = SPEC[k]
	geo = meta[k]
	mass = sp.mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	var cgx: float = geo.rx + geo.wb * sp.wf
	center_of_mass = Vector3(cgx, sp.cg, 0)
	var m := mass
	inertia = Vector3(m * 0.31, m * (geo.L * geo.L + geo.W * geo.W) / 12.0 * 1.05, m * (geo.L * geo.L + 1.9) / 12.0 * 0.95)
	can_sleep = false
	continuous_cd = true
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.05
	collision_layer = 4
	collision_mask = 1 | 2 | 8
	contact_monitor = true
	max_contacts_reported = 4
	for c in get_children():
		remove_child(c)
		c.free()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	pm.bounce = 0.05
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(geo.L - 0.08, 0.62, geo.W - 0.06)
	cs.shape = bx
	cs.position = Vector3(0, geo.wr + 0.36, 0)
	add_child(cs)
	cs = CollisionShape3D.new()
	bx = BoxShape3D.new()
	bx.size = Vector3(geo.L * 0.42, geo.H - 0.95, geo.W - 0.4)
	cs.shape = bx
	cs.position = Vector3(-geo.L * 0.05, geo.H - bx.size.y * 0.5 - 0.02, 0)
	add_child(cs)
	var lib := func(n: String) -> Mesh: return load("res://world/lib/v_%s_%s.res" % [k, n])
	bmat = (load("res://materials/vehicle.tres") as ShaderMaterial).duplicate()
	bmat.set_shader_parameter("single", true)
	cmat = bmat.duplicate()
	gmat = (load("res://materials/car_glass.tres") as ShaderMaterial).duplicate()
	var add := func(mesh: Mesh, mt: Material, p: Node) -> MeshInstance3D:
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.material_override = mt
		p.add_child(i)
		return i
	body = add.call(lib.call("body"), bmat, self)
	glass = add.call(lib.call("glass"), gmat, self)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin = add.call(lib.call("cabin"), cmat, self)
	cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel_node = add.call(lib.call("steer"), cmat, self)
	var a: Dictionary = geo.anchors
	wheel_node.position = v3(a.wheel)
	W.clear()
	spots.clear()
	for i in 4:      # FL FR RL RR
		var f := i < 2
		var s := -1.0 if i % 2 == 0 else 1.0
		var n: MeshInstance3D = add.call(lib.call("wheel"), bmat, self)
		var fz: float = mass * 9.81 * (sp.wf if f else 1.0 - sp.wf) * 0.5
		var rate: float = mass * (sp.wf if f else 1.0 - sp.wf) * 0.5 * pow(TAU * sp.k, 2.0)
		W.append({"p": Vector3(geo.fx if f else geo.rx, geo.wr, s * (geo.W * 0.5 - 0.11)), "f": f, "s": s, "n": n, "w": 0.0, "x": fz / rate, "x0": fz / rate, "k": rate, "c": 2.0 * sp.c * sqrt(rate * mass * (sp.wf if f else 1.0 - sp.wf) * 0.5), "fz": fz, "on": true, "rot": 0.0, "slip": 0.0, "sa": 0.0, "anchor": Vector3.ZERO, "held": false, "y": 0.0})
	for s in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(geo.L * 0.5 + 0.05, 0.66, s * geo.W * 0.34)
		l.rotation = Vector3(deg_to_rad(-3.5), -PI / 2, 0)
		l.spot_range = 48.0
		l.spot_angle = 33.0
		l.spot_attenuation = 0.9
		l.light_energy = 0.0
		l.light_color = Color(1.0, 0.92, 0.78)
		l.light_specular = 0.3
		add_child(l)
		spots.append(l)
	blob = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(geo.L + 0.5, geo.W + 0.5)
	blob.mesh = q
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/blob.gdshader")
	blob.material_override = bm
	blob.position.y = 0.03
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)
	beam = MeshInstance3D.new()
	var bp := PlaneMesh.new()
	bp.size = Vector2(26, 11)
	bp.subdivide_width = 6
	beam.mesh = bp
	var bmm := ShaderMaterial.new()
	bmm.shader = load("res://shaders/beam.gdshader")
	beam.material_override = bmm
	beam.position = Vector3(geo.L * 0.5 + 13.2, 0.07, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	_gauges()
	wip.clear()
	for s in [-0.12, 0.50]:
		var i := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.012, 0.52, 0.018)
		i.mesh = b
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.02, 0.02, 0.02)
		i.material_override = sm
		var piv := Node3D.new()
		piv.position = Vector3(a.gauge[0] + 0.40, a.gauge[2] + 0.045, s * -1.0 + 0.05)
		piv.rotation = Vector3(0, 0, deg_to_rad(58.0))
		add_child(piv)
		piv.add_child(i)
		i.position = Vector3(0, 0.27, 0)
		wip.append(piv)
	refresh_paint()
static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[2], -a[1])
func want_input(angle: float) -> float:      # steering input that would give this road-wheel angle
	return angle / maxf(steer_lim, 0.01)
func refresh_paint() -> void:
	bmat.set_shader_parameter("paint", paint)
func _gauges() -> void:
	gauges = SubViewport.new()
	gauges.size = Vector2i(512, 192)
	gauges.render_target_update_mode = SubViewport.UPDATE_DISABLED
	gauges.disable_3d = true
	var g := preload("res://scripts/gauges.gd").new()
	g.car = self
	g.size = Vector2(512, 192)
	gauges.add_child(g)
	add_child(gauges)
	cmat.set_shader_parameter("gauges", gauges.get_texture())
func torque(r: float) -> float:
	var x: float = r / sp.pk
	var t: float = sp.tq * (1.0 - 0.34 * pow(x - 1.0, 2.0) if x < 1.0 else 1.0 - 0.42 * pow((r - sp.pk) / (sp.red - sp.pk), 2.0))
	return maxf(t, 0.0) * (1.0 - 0.45 * damage) * (1.0 if r < sp.red else 0.0)
func ratio(g: int) -> float:
	return 0.0 if g == 0 else (-float(sp.rev) if g < 0 else float(sp.gears[g - 1])) * sp.fd
func power_kw() -> float:
	return torque(rpm) * rpm / 9549.0
func shift(d: int) -> void:
	var g := clampi(gear + d, -1, sp.gears.size())
	if g != gear and shift_t <= 0.0:
		gear = g
		shift_t = 0.34 if not sp.auto else 0.18
func _auto_box(v: float, dt: float) -> void:
	if manual:
		return
	ath = lerpf(ath, throttle, minf(1.0, dt * (4.0 if throttle > ath else 1.2)))      # a smoothed pedal stops the box hunting between gears
	since += dt
	if gear > 0 and shift_t <= 0.0:
		var up: float = lerpf(sp.idle + 1350.0, sp.red * 0.94, pow(ath, 1.4))
		var r: float = absf(v) / geo.wr * 60.0 / TAU
		var now := r * ratio(gear)
		if gear < sp.gears.size() and now > up and slip_max < 0.35 and since > 0.45:
			shift(1)
			since = 0.0
		elif gear > 1 and r * ratio(gear - 1) < lerpf(sp.idle + 750.0, sp.red * 0.66, ath * ath) and (since > 1.3 or now < sp.idle + 150.0):
			shift(-1)
			since = 0.0
func _physics_process(dt: float) -> void:
	if W.is_empty():
		return
	var b := global_basis
	var v := speed
	shift_t = maxf(0.0, shift_t - dt)
	_auto_box(v, dt)
	# steering: rack speed limit plus speed-dependent authority from available lateral grip
	var lim := deg_to_rad(37.0)
	if absf(v) > 4.0 and assist:
		lim = minf(lim, atan(geo.wb * sp.mu * lerpf(9.5, 6.0, surf_wet) / (v * v)) + deg_to_rad(4.6))
	steer_lim = lim
	steer = move_toward(steer, steer_in * lim, dt * lerpf(2.1, 0.75, clampf(absf(v) / 30.0, 0.0, 1.0)))
	# powertrain
	var drv := [0, 1] if sp.drive == 0 else [2, 3]
	var rt := ratio(gear)
	var wd: float = (W[drv[0]].w + W[drv[1]].w) * 0.5
	var sr := absf(wd * rt) * 60.0 / TAU
	var th := throttle if engine_on and shift_t <= 0.0 else 0.0
	var launch: float = lerpf(sp.idle, sp.idle + 1900.0, th)
	var target := maxf(sr, launch if gear != 0 and sr < launch else sr)
	if gear == 0 or shift_t > 0.0:
		target = lerpf(sp.idle, sp.red, th)
	rpm = lerpf(rpm, clampf(target, sp.idle if engine_on else 0.0, sp.red + 150.0), 1.0 - exp(-dt * 14.0))
	var lock := clampf(sr / maxf(launch, 1.0), 0.0, 1.0)
	var eb: float = -(0.10 + 0.17 * rpm / sp.red) * sp.tq * (1.0 - th) if sr > sp.idle * 1.05 else 0.0
	var creep: float = 0.16 * sp.tq * (1.0 - clampf(absf(v) / 1.9, 0.0, 1.0)) if sp.auto and th < 0.05 and brake < 0.05 and engine_on else 0.0
	var tq := (torque(rpm) * th * (1.0 + 0.55 * (1.0 - lock) * (1.0 if sp.auto else 0.25)) + eb + creep) * rt * 0.91 if shift_t <= 0.0 else 0.0
	load_f = lerpf(load_f, th, 1.0 - exp(-dt * 10.0))
	fuel = maxf(0.0, fuel - (0.00022 + maxf(0.0, power_kw() * th) * 0.000098) * dt)
	temp = lerpf(temp, 90.0 + 9.0 * th * clampf(1.0 - v / 20.0, 0.0, 1.0), dt * 0.012)
	if fuel <= 0.0:
		engine_on = false
	# suspension
	var ss := get_world_3d().direct_space_state
	abs_active = false
	slip_max = 0.0
	var up := b.y
	var cg := global_transform * center_of_mass
	for i in 4:
		var w: Dictionary = W[i]
		var top: Vector3 = global_transform * (w.p + Vector3(0, 0.30, 0))
		var L: float = 0.30 + w.x0 + geo.wr + 0.10
		var q := PhysicsRayQueryParameters3D.create(top, top - up * L, 1 | 2)
		q.exclude = [get_rid()]
		q.hit_back_faces = true
		q.hit_from_inside = false
		var h := ss.intersect_ray(q)
		var x0: float = w.x
		if h.is_empty() or h.normal.dot(up) < 0.35:
			w.on = false
			w.x = maxf(0.0, w.x - dt * 3.0)
			w.fz = 0.0
			w.held = false
			w.y = -(w.x0 - w.x)
		else:
			var d: float = (top - h.position).length() - 0.30 - geo.wr
			w.y = -d
			w.x = clampf(w.x0 - d, 0.0, w.x0 + 0.14)
			var vx: float = (w.x - x0) / dt
			w.on = true
			w.hit = h.position
			w.nr = h.normal
			var bump: float = maxf(0.0, w.x - w.x0 - 0.075) * w.k * 7.0
			w.fz = maxf(0.0, w.k * w.x + w.c * vx * (0.75 if vx > 0 else 1.25) + bump)
	for ax in [0, 2]:
		var t: float = (W[ax].x - W[ax + 1].x) * sp.arb * (1.0 if ax == 0 else 0.55)
		if W[ax].on:
			W[ax].fz = maxf(0.0, W[ax].fz + t)
		if W[ax + 1].on:
			W[ax + 1].fz = maxf(0.0, W[ax + 1].fz - t)
	for i in 4:
		var w: Dictionary = W[i]
		var bt: float = (sp.brake * (0.66 if w.f else 0.34) * 0.5) * brake * 1.0
		if hand and not w.f:
			bt += sp.brake * 0.42
		var dtq: float = tq * 0.5 if i in drv else 0.0
		var J: float = 0.85 + (sp.inertia * rt * rt * 0.5 * lock if i in drv and gear != 0 else 0.0)
		var r: float = geo.wr
		if not w.on:
			w.w += dtq / J * dt
			w.w = move_toward(w.w, 0.0, bt / J * dt)
			continue
		var a: float = -steer * (1.0 + 0.10 * signf(steer) * w.s * minf(absf(steer) * 3.0, 1.0)) if w.f else 0.0
		var fd := (b.x.rotated(b.y, a))
		fd = (fd - w.nr * fd.dot(w.nr)).normalized()
		var sd := fd.cross(w.nr).normalized()
		var rel: Vector3 = w.hit - cg
		var vel := linear_velocity + angular_velocity.cross(rel)
		var vx := vel.dot(fd)
		var vy := vel.dot(sd)
		var ld: float = w.fz / (mass * 2.45)
		var mu: float = sp.mu * (1.10 - 0.10 * ld) * lerpf(1.0, 0.68, surf_wet)
		w.wet = surf_wet
		var fmax: float = mu * w.fz
		var fx := 0.0
		var fy := 0.0
		if absf(vx) < 0.35 and absf(vy) < 0.35 and bt > 60.0 and absf(dtq) < bt:       # static friction: hold on hills
			if not w.held:
				w.held = true
				w.anchor = w.hit
			var dp: Vector3 = w.hit - w.anchor
			var ks := mass * 60.0
			var cd := mass * 9.0
			fx = -ks * dp.dot(fd) - cd * vx
			fy = -ks * dp.dot(sd) - cd * vy
			var mg := Vector2(fx, fy).length()
			if mg > fmax:
				fx *= fmax / mg
				fy *= fmax / mg
				w.held = false
			w.w = vx / r
			w.slip = 0.0
		else:
			w.held = false
			var sub := 4
			var h := dt / sub
			var den := maxf(absf(vx), 2.2)
			var fsum := 0.0
			var imp: float = 1.0 + h * fmax / 0.10 / den * r * r / J * 1.6
			for s in sub:
				var kx: float = (w.w * r - vx) / den
				var bb := bt
				if abs_on and brake > 0.05 and kx * signf(vx) < -0.16 and absf(vx) > 2.5 and not (hand and not w.f):
					bb *= 0.12
					abs_active = true
				var dd := dtq
				if tcs_on and signf(w.w) == signf(dtq) and absf(w.w * r) > absf(vx) * 1.14 + 0.45:
					dd *= 0.3
				var sx := kx / 0.10
				var sy := vy / den / 0.125
				var rho := sqrt(sx * sx + sy * sy) + 1e-6
				var mf := sin(1.52 * atan(1.45 * rho))
				var F := fmax * mf
				fx = F * sx / rho
				fy = -F * sy / rho
				fsum += fx / sub
				w.w += (dd - fx * r) / J * h / imp
				var br := bb / J * h
				if absf(w.w) <= br and bb > 0.0 and absf(dd - fx * r) < bb:
					w.w = 0.0
				else:
					w.w = move_toward(w.w, 0.0, br)
				w.w = move_toward(w.w, 0.0, (0.012 * w.fz * r) / J * h)
				w.slip = rho
			fx = fsum
			var msh: float = mass * 0.25
			var cap := absf(vy) * msh / dt * 0.55
			fy = clampf(fy, -cap, cap)
			var cx := absf(w.w * r - vx) * msh / dt * 0.75 + absf(dtq / r) + 1.0
			fx = clampf(fx, -cx, cx)
			if absf(vx) > 1.5:
				slip_max = maxf(slip_max, w.slip - 0.75)
		apply_force(w.nr * w.fz + fd * fx + sd * fy, w.hit + up * (0.10 if w.f else 0.12) - global_position)
	# Tehran air density ~1.06 kg/m3 at 1200 m
	var av := linear_velocity.length()
	apply_central_force(-linear_velocity * av * 0.5 * 1.06 * sp.cda)
	if av > 0.1:
		odo += av * dt
	var on := 0
	for w in W:
		on += int(w.on)
	air = 0.0 if on > 1 else air + dt
	impact = maxf(impact * exp(-dt * 6.0), (linear_velocity - last_v).length() / (9.81 * dt) if get_contact_count() > 0 else 0.0)
	if get_contact_count() > 0 and (linear_velocity - last_v).length() > 1.2:
		damage = minf(1.0, damage + (linear_velocity - last_v).length() * 0.012)
	last_v = linear_velocity
func _process(dt: float) -> void:
	if W.is_empty():
		return
	for w in W:
		w.rot = fmod(w.rot - w.w * dt, TAU)
		w.n.transform = Transform3D(Basis(Vector3.UP, -steer if w.f else 0.0) * Basis(Vector3.FORWARD, -w.rot), w.p + Vector3(0, clampf(w.y, -0.12, 0.12), 0))
	var rk: float = 0.42 if kind == "suv" else 0.40
	wheel_node.transform = Transform3D(Basis(Vector3(0, 0, 1), -rk + 0.02) * Basis(Vector3.RIGHT, steer * 14.5), wheel_node.position)
	var st := Vector4(1.0 if lights > 0 else 0.0, (1.0 if brake > 0.04 else 0.0) + (2.0 if gear < 0 else 0.0), ind, dirt)
	bmat.set_shader_parameter("state", st)
	cmat.set_shader_parameter("state", st)
	beam.visible = lights > 0 and glare > 0.2
	(beam.material_override as ShaderMaterial).set_shader_parameter("power", (1.0 if lights < 2 else 1.7) * glare)
	for l in spots:
		l.light_energy = [0.0, 12.0, 26.0][lights] * glare
		l.visible = lights > 0
	if wiper or wip_a > 0.01:
		wip_a = fmod(wip_a + dt * 1.05, 2.0) if wiper or absf(wip_a - 2.0) > 0.05 else 0.0
	if not wiper and (wip_a < 0.05 or wip_a > 1.95):
		wip_a = 0.0
	for p in wip:
		p.rotation = Vector3(-(0.5 - 0.5 * cos(wip_a * PI)) * 1.45 + 1.32, 0, deg_to_rad(58.0))
		p.rotation_order = EULER_ORDER_XYZ
func place(p: Vector3, yaw: float) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.06, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	last_v = Vector3.ZERO
	steer = 0.0
	reset_physics_interpolation()
	for w in W:
		w.w = 0.0
		w.held = false
		w.x = w.x0
	gear = 1
