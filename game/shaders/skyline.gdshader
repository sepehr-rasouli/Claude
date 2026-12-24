shader_type spatial;
render_mode fog_disabled, shadows_disabled;
// Alborz relief. Haze is computed here so that visibility can follow the smog/rain state.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; uniform vec3 haze_col : source_color = vec3(0.7, 0.72, 0.74); uniform float haze_km = 30.0; uniform float snow_line = 2900.0; uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); uniform vec3 sun_col = vec3(1.0); uniform vec3 amb = vec3(0.2);
varying vec3 wp; varying vec3 gn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; gn = NORMAL; }
void fragment() {
	float d = length(wp - CAMERA_POSITION_WORLD) * 0.001; float n = texture(noise_tex, wp.xz * 0.00021).r * 0.6 + texture(noise_tex, wp.xz * 0.0009).g * 0.4; vec3 c = mix(vec3(0.30, 0.255, 0.20), vec3(0.42, 0.36, 0.29), n);
	c = mix(c, vec3(0.46, 0.43, 0.39), smoothstep(9.0, 2.0, d) * 0.7); float alt = wp.y + 1190.0; c = mix(c, vec3(0.88, 0.91, 0.96), smoothstep(-160.0, 260.0, alt - snow_line + (n - 0.5) * 900.0 - gn.z * 260.0));
	vec3 N = normalize(gn); float l = max(dot(N, sun_dir), 0.0); vec3 lit = c * (sun_col * l * 0.85 + amb); float h = 1.0 - exp(-d / max(haze_km, 0.5) * mix(1.0, 0.55, smoothstep(200.0, 2200.0, wp.y))); ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = mix(lit, haze_col, h);
}
