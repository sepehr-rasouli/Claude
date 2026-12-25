shader_type spatial;
render_mode cull_disabled;
// Glazed tilework, murals, labels and posters. UV2.x: 0 atlas, 4 solid colour, 10+k tile cell k repeated. UV2.y = night glow (lit panels).
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness; global uniform float night; global uniform float snow;
varying flat vec2 k; varying vec3 wp; varying vec3 wn;
void vertex() { k = UV2; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	vec3 c = COLOR.rgb; float m = floor(k.x + 0.5); float g = texture(noise_tex, (wp.xz + wp.y) * 0.17).g; ROUGHNESS = 0.55;
	if (m >= 10.0) {
		// 512 px cells at y 1024 of a 4096 x 3072 atlas; explicit gradients keep the repeat free of seams
		vec2 s = vec2(0.125, 0.166667); vec2 f = 0.008 + 0.984 * fract(UV); c = textureGrad(art, (vec2(m - 10.0, 2.0) + f) * s, dFdx(UV) * s, dFdy(UV) * s).rgb; ROUGHNESS = 0.22; SPECULAR = 0.6;
	} else if (m < 0.5) { c = texture(art, UV).rgb; ROUGHNESS = 0.6; }
	EMISSION = c * night * k.y * 1.4;
	c *= 0.80 + 0.30 * g; c = mix(c, vec3(0.84, 0.87, 0.92), snow * smoothstep(0.6, 0.9, wn.y)); ALBEDO = c * mix(1.0, 0.78, wetness); ROUGHNESS *= mix(1.0, 0.5, wetness);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
