shader_type spatial;
render_mode cull_disabled;
global uniform float wetness; global uniform float night; global uniform float snow;
uniform float phase_ns = 0.0; uniform float phase_ew = 0.0; uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying flat float k; varying flat float v; varying vec3 lp; varying vec3 wn;
void vertex() { k = floor(UV2.x + 0.5); v = INSTANCE_CUSTOM.x; lp = VERTEX; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	vec3 c = COLOR.rgb; float g = texture(noise_tex, lp.xz * 0.6 + lp.y * 0.37 + v).g; ROUGHNESS = 0.85; c *= 0.72 + 0.5 * g;
	if (k == 4.0) { METALLIC = 0.35; ROUGHNESS = 0.45; } else if (k == 9.0) ROUGHNESS = 0.4; else if (k == 3.0) { ROUGHNESS = 0.08; SPECULAR = 0.8; }
	if (k == 2.0) EMISSION = COLOR.rgb * night * (UV2.y > 0.5 ? 1.2 : 9.0);
	if (k >= 6.0 && k <= 8.0) { float st = mod(v, 2.0) > 0.5 ? phase_ns : phase_ew; float on = 1.0 - step(0.25, abs(st - (k - 6.0))); vec3 e = k == 6.0 ? vec3(1.0, 0.04, 0.02) : (k == 7.0 ? vec3(1.0, 0.5, 0.02) : vec3(0.03, 1.0, 0.35)); c = e * 0.12; EMISSION = e * on * 5.0; }
	c = mix(c, vec3(0.84, 0.87, 0.92), snow * smoothstep(0.6, 0.9, wn.y)); ALBEDO = c * mix(1.0, 0.72, wetness); ROUGHNESS *= mix(1.0, 0.55, wetness);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
