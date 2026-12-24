shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; uniform bool single = true; uniform vec3 paint = vec3(0.0); uniform vec4 state = vec4(0.0); uniform float inside = 0.0; uniform float rain = 0.0; uniform float wiper = -1.0; uniform float fog_g = 0.0; varying vec3 lp; varying flat float k;
void vertex() { lp = VERTEX; k = UV2.x; }
void fragment() {
	float fr = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 4.0); vec3 g = texture(noise_tex, lp.zy * 0.8).rgb; ROUGHNESS = 0.03; SPECULAR = 0.7; METALLIC = 0.0; if (!FRONT_FACING) NORMAL = -NORMAL; ALBEDO = vec3(0.01, 0.014, 0.014); float a = mix(0.62, 0.09 + 0.30 * fr + 0.05 * g.g, inside);
	if (k > 1.5) { ALBEDO = vec3(0.015); ROUGHNESS = 0.7; a = 1.0; }
	else if (rain > 0.01) {     // beads that slide with time; the wiped sector stays clear
		vec2 p = vec2(lp.z * 26.0, lp.y * 30.0); vec2 id = floor(p); float h = fract(sin(dot(id, vec2(41.3, 289.1))) * 45758.5); vec2 f = fract(p) - 0.5 - (vec2(h, fract(h * 31.0)) - 0.5) * 0.6; float life = fract(TIME * (0.12 + h * 0.2) + h); float d = smoothstep(0.24 * (1.0 - life) * step(1.0 - rain, h + 0.25), 0.0, length(f)); bool ws = lp.x > 0.2; float clear = 0.0; if (ws && wiper >= 0.0) clear = 0.85 * smoothstep(1.1, 0.7, abs(lp.z) * 1.4);
		d *= 1.0 - clear; NORMAL = normalize(NORMAL + vec3(f * d * 2.2, 0.0)); ALBEDO = mix(ALBEDO, vec3(0.55, 0.60, 0.64), d * 0.5); a = max(a, d * 0.45);
	}
	a = mix(a, 0.75, fog_g * smoothstep(0.35, 0.8, g.r)); ALBEDO = mix(ALBEDO, vec3(0.6), fog_g * 0.5); ALPHA = a;
}
