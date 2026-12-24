class_name Env extends Node3D
## Sun/moon, sky, haze, weather and season. Solar position is computed for Tehran's coordinates and civil time (UTC+3:30).
const LAT := 35.6997
const LON := 51.3380
# 0 clear 1 smog 2 cloudy 3 rain 4 snow
var time_h := 16.7
var day := 285
var time_scale := 60.0
var weather := 0
var sun := DirectionalLight3D.new()
var we := WorldEnvironment.new()
var e := Environment.new()
var sky_m := ShaderMaterial.new()
var skyline: ShaderMaterial
var wet := 0.0
var snow := 0.0
var smog := 0.35
var cover := 0.25
var rain := 0.0
var night := 0.0
var clear_air := 0.0
var refl_t := 0.0
var precip := GPUParticles3D.new()
var snowp := GPUParticles3D.new()
var low := false
const W := {0: [0.22, 0.22, 0.0], 1: [1.0, 0.10, 0.0], 2: [0.30, 0.72, 0.0], 3: [0.25, 0.95, 1.0], 4: [0.35, 0.95, 1.0]}
func _init() -> void:
	name = "Env"
func _ready() -> void:
	sky_m.shader = load("res://shaders/sky.gdshader")
	sky_m.set_shader_parameter("noise_tex", load("res://textures/noise.png"))
	var s := Sky.new()
	s.sky_material = sky_m
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	e.background_mode = Environment.BG_SKY
	e.sky = s
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_white = 6.0
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_aerial_perspective = 0.55
	e.fog_sky_affect = 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.3
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.04
	e.adjustment_contrast = 1.03
	we.environment = e
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.18
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.directional_shadow_fade_start = 0.75
	sun.light_angular_distance = 0.0
	add_child(sun)
	_particles(precip, Vector3(0.012, 0.55, 0.012), -24.0, 1400, Color(0.75, 0.8, 0.86, 0.22))
	_particles(snowp, Vector3(0.035, 0.035, 0.035), -2.2, 1300, Color(0.95, 0.97, 1.0, 0.85))
	snap()
	apply()
func _particles(p: GPUParticles3D, sz: Vector3, vy: float, n: int, c: Color) -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(16, 1, 16)
	m.direction = Vector3(0.06, -1, 0.03)
	m.spread = 2.0 if vy < -10 else 14.0
	m.initial_velocity_min = -vy * 0.85
	m.initial_velocity_max = -vy * 1.1
	m.gravity = Vector3.ZERO
	p.process_material = m
	var b := BoxMesh.new()
	b.size = sz
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = c
	sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # keeps drops out of the cabin
	sm.distance_fade_min_distance = 2.6
	sm.distance_fade_max_distance = 4.0
	b.material = sm
	p.draw_pass_1 = b
	p.amount = n
	p.lifetime = 16.0 / -vy if vy < -10 else 7.0
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
func sun_angles(h: float) -> Vector2:            # altitude, azimuth from north (rad) — NOAA approximation
	var g := TAU / 365.0 * (day - 1 + (h - 12.0) / 24.0)
	var eq := 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
	var dec := 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
	var ha := deg_to_rad((h * 60.0 + eq + 4.0 * LON - 60.0 * 3.5) / 4.0 - 180.0)
	var la := deg_to_rad(LAT)
	var alt := asin(sin(la) * sin(dec) + cos(la) * cos(dec) * cos(ha))
	return Vector2(alt, atan2(-sin(ha) * cos(dec), sin(dec) * cos(la) - cos(dec) * sin(la) * cos(ha)))
func dir(a: Vector2) -> Vector3:
	return Vector3(cos(a.x) * sin(a.y), sin(a.x), -cos(a.x) * cos(a.y))
func snap() -> void:
	var w: Array = W[weather]
	smog = w[0]
	cover = w[1]
	rain = w[2]
	wet = 1.0 if weather == 3 else 0.0
	snow = 0.9 if weather == 4 else 0.0
func _process(dt: float) -> void:
	time_h += dt * time_scale / 3600.0
	if time_h >= 24.0:
		time_h -= 24.0
		day = day % 365 + 1
	var w: Array = W[weather]
	var k := dt * 0.05
	smog = move_toward(smog, w[0] - clear_air * 0.2, k)
	cover = move_toward(cover, w[1], k)
	rain = move_toward(rain, w[2], k * 2.0)
	wet = move_toward(wet, 1.0 if weather == 3 else 0.0, dt * (0.03 if weather == 3 else 0.006))
	snow = move_toward(snow, 0.9 if weather == 4 else 0.0, dt * 0.02)
	clear_air = move_toward(clear_air, 1.0 if weather == 3 else 0.0, dt * (0.02 if weather == 3 else 0.001))
	apply()
	var c := get_viewport().get_camera_3d()
	if c:
		precip.global_position = c.global_position + Vector3(0, 9, 0)
		snowp.global_position = precip.global_position
	precip.emitting = weather == 3 and rain > 0.2
	snowp.emitting = weather == 4 and rain > 0.2
func apply() -> void:
	var a := sun_angles(time_h)
	var alt := rad_to_deg(a.x)
	var d := dir(a)
	var dayf := smoothstep(-6.0, 10.0, alt)
	var gold := smoothstep(-4.0, 3.0, alt) * (1.0 - smoothstep(6.0, 28.0, alt))
	night = 1.0 - smoothstep(-5.0, 3.0, alt)
	var thick := smoothstep(0.55, 0.95, cover)
	var sc := Color(1.0, 0.955, 0.89).lerp(Color(1.0, 0.60, 0.30), gold).lerp(Color(0.9, 0.80, 0.66), smog * 0.4)
	var up := alt > -1.0
	sun.look_at_from_position(Vector3.ZERO, -(d if up else Vector3(0.35, 0.8, 0.3)), Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = sc if up else Color(0.55, 0.66, 0.95)
	sun.light_energy = (1.55 * smoothstep(-1.0, 9.0, alt) * (1.0 - 0.93 * thick) * (1.0 - 0.30 * smog)) if up else 0.05
	var zen := Color(0.012, 0.016, 0.032).lerp(Color(0.12, 0.29, 0.50), dayf)
	zen = zen.lerp(Color(0.08, 0.15, 0.27), (1.0 - smoothstep(-4.0, 8.0, alt)) * dayf)
	zen = zen.lerp(Color(0.44, 0.47, 0.50) * maxf(dayf, 0.02), smog * 0.45 + thick * 0.35)
	var hor := Color(0.105, 0.082, 0.064).lerp(Color(0.62, 0.68, 0.74), dayf)
	hor = hor.lerp(Color(0.84, 0.66, 0.50) * maxf(dayf, 0.05), gold * 0.42)
	hor = hor.lerp(Color(0.60, 0.56, 0.49) * maxf(dayf, 0.09), smog * 0.65)
	hor = hor.lerp(Color(0.55, 0.57, 0.59) * maxf(dayf, 0.07), thick * 0.7)
	for p in [["sun_dir", d], ["zenith", zen], ["horizon", hor], ["glow", sc], ["cover", cover], ["smog", smog], ["stars", night * (1.0 - smog)], ["sun_power", smoothstep(-6.0, 2.0, alt) * (1.0 - thick)], ["cloud_col", Color(0.03, 0.028, 0.026).lerp(Color(0.95, 0.94, 0.93).lerp(Color(1.0, 0.72, 0.50), gold), dayf) * (1.0 - thick * 0.42)], ["cloud_dark", Color(0.018, 0.017, 0.018).lerp(Color(0.50, 0.53, 0.58).lerp(Color(0.46, 0.36, 0.38), gold), dayf) * (1.0 - thick * 0.38)]]:
		sky_m.set_shader_parameter(p[0], p[1])
	var haze := lerpf(34.0, 5.0, smog) * lerpf(1.0, 0.32, maxf(thick * rain, 0.0))
	haze *= 1.0 + clear_air * 1.2 * (1.0 - rain)
	e.fog_density = 1.0 / (haze * 1000.0) * 1.5
	e.fog_light_color = hor
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.12 * (1.0 - night)
	e.ambient_light_color = Color(0.50, 0.42, 0.35)      # city light scattered back from haze and facades
	e.ambient_light_energy = lerpf(1.0, 0.42, night)
	e.ambient_light_sky_contribution = lerpf(1.0, 0.45, night)
	e.tonemap_exposure = lerpf(1.18, 1.95, night) * (1.0 + 0.75 * smoothstep(-9.0, -1.0, alt) * (1.0 - smoothstep(0.0, 12.0, alt))) * lerpf(1.0, 1.28, thick * (1.0 - night))
	RenderingServer.global_shader_parameter_set("night", smoothstep(0.35, 0.95, night))
	RenderingServer.global_shader_parameter_set("wetness", wet)
	RenderingServer.global_shader_parameter_set("snow", snow)
	RenderingServer.global_shader_parameter_set("autumn", smoothstep(278.0, 325.0, day) if day > 200 else 1.0 - smoothstep(75.0, 100.0, day))
	RenderingServer.global_shader_parameter_set("sway", 0.4 + rain * 0.8)
	if skyline:
		for p in [["haze_col", hor], ["haze_km", haze * 1.15], ["sun_dir", d], ["sun_col", Color(sc.r, sc.g, sc.b) * sun.light_energy * 0.6 if up else Color.BLACK], ["amb", Vector3(zen.r, zen.g, zen.b) * 0.9 + Vector3.ONE * 0.12 * dayf], ["snow_line", 2350.0 if day < 100 or day > 330 or weather == 4 else (3100.0 if day < 150 or day > 300 else 4600.0)]]:
			skyline.set_shader_parameter(p[0], p[1])
