shader_type spatial;
render_mode depth_draw_opaque;
// Ground, kerbs, walls and paint. World-space mapping; layer index in UV2.x. UV2.y: 1 painted kerb, 2 emissive strip.
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness; global uniform float night; global uniform float snow;
varying vec3 wp; varying flat float layer; varying flat float kind; varying vec3 gn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; gn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); layer = floor(UV2.x + 0.5); kind = floor(UV2.y + 0.5);
}
void fragment() {
	vec3 an = abs(gn); vec2 uv; vec3 T; vec3 B;
	if (an.y > 0.6) { uv = wp.xz; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 0.0, -1.0); }
	else if (an.x > an.z) { uv = vec2(wp.z, -wp.y); T = vec3(0.0, 0.0, 1.0); B = vec3(0.0, 1.0, 0.0); }
	else { uv = vec2(wp.x, -wp.y); T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 1.0, 0.0); }
	float sc = layer == 0.0 ? 0.2 : (layer == 3.0 ? 0.33 : 0.25);
	vec4 a = texture(alb, vec3(uv * sc, layer)); vec4 n = texture(nrm, vec3(uv * sc, layer));
	vec3 big = texture(noise_tex, uv * 0.0127).rgb; vec3 mid = texture(noise_tex, uv * 0.071 + 0.37).rgb;
	vec3 c = a.rgb * COLOR.rgb; float r = n.b; float al = 1.0;
	if (layer == 0.0) {
		// old/new asphalt fields, repaired patches, oil in wheel paths; second sample hides tiling
		c = mix(c, texture(alb, vec3(uv.yx * 0.083 + 0.5, 0.0)).rgb, 0.35);
		float age = smoothstep(0.38, 0.62, big.r); c *= mix(vec3(0.80, 0.81, 0.84), vec3(1.42, 1.38, 1.30), age);
		vec2 cell = floor(uv / vec2(7.0, 5.0)); float h = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5); vec2 f = fract(uv / vec2(7.0, 5.0));
		float patch_ = step(0.93, h) * step(0.18, f.x) * step(f.x, 0.62) * step(0.2, f.y) * step(f.y, 0.7); c = mix(c, c * 0.66, patch_); r = mix(r, 0.93, patch_);
		c *= 0.86 + 0.28 * mid.g;
	} else c *= 0.84 + 0.32 * mix(big.g, mid.r, 0.5);
	if (layer == 7.0) { al = smoothstep(0.15, 0.5, a.a + 0.25 * mid.r); c = COLOR.rgb * (0.72 + 0.28 * a.rgb); }
	if (kind == 1.0) { float s = step(0.5, fract((wp.x + wp.z) * 0.42)); float wear = smoothstep(0.35, 0.6, mid.r + 0.2 * big.b); c = mix(mix(vec3(0.72, 0.50, 0.06), vec3(0.05), s), c, 0.35 + 0.6 * wear); }
	float up = smoothstep(0.7, 0.95, gn.y);
	// rain: darkening, then standing water in the hollows of the noise field
	float wet = wetness * mix(0.55, 1.0, up); float puddle = up * smoothstep(0.60, 0.72, big.b * 0.6 + mid.g * 0.4 + wetness * 0.16) * smoothstep(0.35, 0.9, wetness) * (layer == 3.0 ? 0.0 : 1.0);
	c *= mix(1.0, layer == 7.0 ? 0.8 : 0.55, wet); r = mix(r, r * 0.42, wet); r = mix(r, 0.04, puddle);
	float sn = snow * up * smoothstep(0.25, 0.6, mid.r + snow * 0.4 - (layer == 0.0 ? 0.28 : 0.0)); c = mix(c, vec3(0.82, 0.85, 0.90), sn); r = mix(r, 0.85, sn);
	vec3 nt = vec3(n.rg * 2.0 - 1.0, 0.0); nt.xy *= mix(1.0, 0.1, max(puddle, sn)); nt.z = sqrt(max(0.05, 1.0 - dot(nt.xy, nt.xy)));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(T * nt.x + B * nt.y + gn * nt.z), 0.0)).xyz);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c; ROUGHNESS = clamp(r, 0.04, 1.0); SPECULAR = mix(0.35, 0.6, wet);
	if (kind == 2.0) { ALBEDO = vec3(0.9); EMISSION = COLOR.rgb * 3.0; al = 1.0; }
	ALPHA = al;
}
