shader_type spatial;
render_mode cull_disabled;
// Facade dressing and sign boards. UV2.x: 2 = stone (UV2.y=1) or shop sign when UV2.y=0; 4 = solid colour
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness; global uniform float night;
varying vec3 wp; varying flat vec2 k;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; k = UV2; }
void fragment() {
	float g = texture(noise_tex, (wp.xz + wp.y) * 0.13).g; vec3 c = COLOR.rgb;
	if (k.x < 3.0 && k.y < 0.5) { c = texture(signs, UV).rgb; float on = step(0.22, fract(sin(floor(UV.x * 3.0) * 7.1 + floor(UV.y * 16.0) * 3.7) * 91.7)); EMISSION = c * night * on * 1.25; c *= 0.86 + 0.2 * g; ROUGHNESS = 0.42; }
	else { c *= 0.72 + 0.5 * g; ROUGHNESS = k.x < 3.0 ? 0.8 : 0.6; }
	ALBEDO = c * mix(1.0, 0.75, wetness); ROUGHNESS *= mix(1.0, 0.5, wetness); if (!FRONT_FACING) NORMAL = -NORMAL;
}
