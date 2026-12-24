shader_type spatial;
render_mode cull_disabled;
// Shared by player car, traffic, parked cars and pedestrians. UV2.x = material id (see pipeline/make_vehicles.py).
// COLOR(instance) = paint. INSTANCE_CUSTOM: x lights, y brake(1)+reverse(2), z indicators (1 L, 2 R, 3 both), w dirt/plate seed
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; uniform sampler2D plates : source_color, filter_linear_mipmap; global uniform float wetness; global uniform float snow; global uniform float night;
uniform bool single = false; uniform vec3 paint : source_color = vec3(0.8); uniform vec4 state = vec4(0.0); uniform float walk = 0.0; uniform sampler2D gauges : source_color, filter_linear;
varying flat vec4 st; varying flat float k; varying vec3 lp; varying vec3 pc; varying vec3 vc; varying flat float sub;
void vertex() {
	k = floor(UV2.x + 0.5); sub = UV2.y; lp = VERTEX; st = single ? state : INSTANCE_CUSTOM; vc = COLOR.rgb;
	if (single) pc = paint; else pc = COLOR.rgb;
	if (walk > 0.5 && INSTANCE_CUSTOM.x > 0.0) { float ph = TIME * INSTANCE_CUSTOM.x * 4.2 + INSTANCE_CUSTOM.w * 20.0; float s = VERTEX.z < 0.0 ? 1.0 : -1.0; float a = sin(ph) * 0.5 * s; if (VERTEX.y < 0.92 && abs(VERTEX.z) < 0.19) { float h = 0.92 - VERTEX.y; VERTEX.x += sin(a) * h; VERTEX.y += (1.0 - cos(a)) * h; } else if (abs(VERTEX.z) > 0.17 && VERTEX.y < 1.42) VERTEX.x -= sin(a * 0.8) * (1.42 - VERTEX.y); }
}
float ramp(float id) { return 1.0 - step(0.5, abs(k - id)); }
void fragment() {
	vec3 g = texture(noise_tex, lp.xy * 0.23 + st.w).rgb; vec3 c = vc; float r = 0.7; float m = 0.0; float blink = step(0.5, fract(TIME * 1.45)); vec3 e = vec3(0.0);
	float dirt = clamp((0.75 - lp.y) * 0.9 + (g.g - 0.5) * 0.9, 0.0, 1.0) * (0.25 + 0.6 * fract(st.w * 13.0));
	if (k < 0.5) { c = single ? pc : pc; if (single) c *= mix(vec3(1.0), vc, 0.0); r = 0.30; m = 0.12; CLEARCOAT = 0.9; CLEARCOAT_ROUGHNESS = 0.05; c = mix(c, vec3(0.36, 0.31, 0.25), dirt * 0.55); r = mix(r, 0.8, dirt * 0.7); if (snow > 0.5) c = mix(c, vec3(0.86), smoothstep(0.7, 1.0, lp.y) * 0.4); }
	else if (k < 1.5) { c = vec3(0.012, 0.016, 0.018); r = 0.05; SPECULAR = 0.9; }
	else if (k < 2.5) { c = (single ? vc : vec3(0.35)) * vec3(0.055, 0.056, 0.06) * 2.0; r = 0.72; c = mix(c, vec3(0.22, 0.19, 0.16), dirt * 0.5); }
	else if (k < 3.5) { float l = 0.5 + 0.5 * sin(UV.x * 60.0); c = vec3(0.50, 0.53, 0.55) * (0.55 + 0.45 * l); r = 0.10; m = 0.55; e = vec3(1.0, 0.93, 0.78) * st.x * 7.0 * smoothstep(0.55, 0.1, distance(UV, vec2(0.5))); }
	else if (k < 4.5) { c = vec3(0.34, 0.012, 0.012); r = 0.16; e = vec3(1.0, 0.03, 0.015) * (st.x * 0.55 + (mod(st.y, 2.0) > 0.5 ? 3.6 : 0.0)); }
	else if (k < 5.5) { c = vec3(0.62, 0.24, 0.03); r = 0.16; e = vec3(1.0, 0.38, 0.02) * (mod(st.z, 2.0) > 0.5 ? 5.0 * blink : 0.0); }
	else if (k < 6.5) { c = vec3(0.62, 0.24, 0.03); r = 0.16; e = vec3(1.0, 0.38, 0.02) * (st.z > 1.5 ? 5.0 * blink : 0.0); }
	else if (k < 7.5) { c = sub > 0.5 ? vec3(0.75) : vec3(0.62, 0.63, 0.65); r = sub > 0.5 ? 0.03 : 0.28; m = sub > 0.5 ? 1.0 : 0.85; }
	else if (k < 8.5) { c = vc * (0.85 + 0.3 * g.b); if (sub > 0.5) { float w = 0.5 + 0.5 * sin(UV.x * 70.0); c *= 0.86 + 0.18 * w; } r = 0.88; }
	else if (k < 9.5) { c = vec3(0.6); r = 0.15; e = vec3(1.0) * (st.y > 1.5 ? 3.0 : 0.0); }
	else if (k < 10.5) { float row = floor(fract(st.w * 7.0) * 15.99); c = texture(plates, vec2(UV.x, (UV.y + row) / 16.0)).rgb; r = 0.4; }
	else if (k < 11.5) { c = vec3(0.028); r = 0.92; c = mix(c, vec3(0.2, 0.17, 0.14), 0.25 * g.g); }
	else if (k < 12.5) { c = vc; r = 0.6; }
	else { c = texture(gauges, UV).rgb; r = 0.25; e = c * mix(0.25, 1.1, st.x); }
	if (!FRONT_FACING) { NORMAL = -NORMAL; if (k < 0.5) { c = vec3(0.17, 0.165, 0.155); CLEARCOAT = 0.0; r = 0.95; m = 0.0; } }
	ALBEDO = c; METALLIC = m; ROUGHNESS = r * mix(1.0, 0.75, wetness); EMISSION = e;
}
