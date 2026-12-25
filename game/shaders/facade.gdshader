shader_type spatial;
// Building walls: 22 original PBR layers. UV2 = (layer, building seed). Alpha channel of the array = glazing mask.
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray gnd : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness; global uniform float night; global uniform float snow;
varying vec3 wp; varying vec3 gn; varying flat float layer; varying flat float seed; varying vec3 vt;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; gn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); layer = floor(UV2.x + 0.5); seed = UV2.y; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp); vec2 uv = UV; float dist = length(CAMERA_POSITION_WORLD - wp);
	vec3 big = texture(noise_tex, vec2(wp.x + wp.z, wp.y) * 0.021 + seed).rgb;
	if (layer > 15.5 && layer < 16.5) {
		vec3 c = texture(gnd, vec3(wp.xz * 0.25, 6.0)).rgb * COLOR.rgb * (0.75 + 0.5 * big.g); c = mix(c, vec3(0.84, 0.87, 0.92), snow * 0.95); ALBEDO = c * mix(1.0, 0.6, wetness * (1.0 - snow)); ROUGHNESS = mix(0.95, 0.35, wetness);
	} else {
		vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), gn)); vec3 vl = vec3(dot(V, T), V.y, max(dot(V, gn), 0.18));
		float sl = layer > 16.5 ? layer - 1.0 : layer; vec4 a = texture(alb, vec3(uv, sl)); vec4 n = texture(nrm, vec3(uv, sl)); float glass = smoothstep(0.35, 0.8, a.a); bool shop = layer > 8.5 && layer < 14.5 && layer != 11.0 && layer != 12.0 || layer > 20.5;
		if (glass > 0.01 && dist < 90.0) {                  // depth behind the glazing by parallax
			vec2 off = vl.xy / vl.z * (shop ? 0.75 : 0.22); vec2 q = uv + vec2(-off.x / 6.4, off.y / 3.2); vec2 cell = floor(uv * vec2(2.0, 1.0)); q = clamp(q, (cell + vec2(0.05, 0.10)) / vec2(2.0, 1.0), (cell + vec2(0.95, 0.75)) / vec2(2.0, 1.0));
			vec4 b = texture(alb, vec3(q, sl)); a.rgb = mix(a.rgb, b.rgb, glass * step(0.3, b.a));
		}
		vec2 id = floor(uv * vec2(2.0, 1.0)); float h = h2(id + seed * 91.0); vec3 tint = mix(vec3(1.0), COLOR.rgb, 1.0 - glass);
		vec3 c = a.rgb * tint; float base = clamp(1.0 - (wp.y - (MODEL_MATRIX[3].y)) * 0.0, 0.0, 1.0);
		c *= mix(0.80 + 0.40 * big.r, 1.0, glass); c *= mix(0.62, 1.0, smoothstep(0.0, 0.10, fract(-uv.y)) * 0.6 + 0.4 * step(1.0, -uv.y));
		float r = mix(n.b, 0.06, glass); r = mix(r, r * 0.6, wetness * (1.0 - glass));
		vec3 nt = vec3((n.rg * 2.0 - 1.0) * (1.0 - glass) * 0.9 * clamp(1.4 - dist * 0.012, 0.0, 1.0), 0.0); nt.xy += glass * (vec2(h, h2(id.yx + seed)) - 0.5) * 0.035; nt.z = sqrt(max(0.05, 1.0 - dot(nt.xy, nt.xy)));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(T * nt.x + vec3(0.0, 1.0, 0.0) * nt.y + gn * nt.z), 0.0)).xyz);
		ALBEDO = c * mix(1.0, 0.75, wetness * (1.0 - glass)); ROUGHNESS = clamp(r, 0.05, 1.0); SPECULAR = mix(0.4, 0.75, glass); METALLIC = 0.0;
		float lit = shop ? step(h, 0.82) : step(h, layer == 5.0 ? 0.30 : 0.42); vec3 warm = mix(vec3(1.0, 0.70, 0.38), vec3(0.85, 0.93, 1.0), step(0.72, fract(h * 17.0)));
		EMISSION = glass * night * lit * warm * (shop ? a.rgb * 2.1 : (0.10 + 0.9 * a.rgb) * (0.5 + fract(h * 7.0)));
	}
}
