shader_type spatial;
render_mode diffuse_lambert_wrap;
// Moss and soil lawn floor. COLOR.r is moss, COLOR.g is bare soil, COLOR.b is
// shade, and 1 - COLOR.a is sand.

uniform vec3 moss_light : source_color = vec3(0.58, 0.67, 0.27);
uniform vec3 moss_dark : source_color = vec3(0.29, 0.42, 0.17);
uniform vec3 soil : source_color = vec3(0.46, 0.36, 0.26);
uniform vec3 soil_light : source_color = vec3(0.68, 0.56, 0.41);
uniform vec3 sand_dark : source_color = vec3(0.78, 0.62, 0.38);
uniform vec3 sand_light : source_color = vec3(0.95, 0.83, 0.58);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;

// Smooth noise, 64 cells across and repeating. Reading it is far cheaper on a
// phone than working it out three times for every pixel, and its mipmaps stop
// distant ground from shimmering.
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap, hint_default_white;

float noise(vec2 p) {
	return texture(noise_map, p / 64.0).r;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float broad = noise(world_pos.xz * 0.11);
	float grain = noise(world_pos.xz * 0.9);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(30.0, 110.0, dist);
	float fine = mix(0.5, noise(world_pos.xz * 3.7), detail);
	float soil_mask = smoothstep(0.38, 0.62, COLOR.g + (grain - 0.5) * 0.5 + (fine - 0.5) * 0.25);
	vec3 moss = mix(moss_dark, moss_light, clamp(broad * 0.55 + grain * 0.3 + fine * 0.35 - 0.1, 0.0, 1.0));
	vec3 earth = mix(soil, soil_light, clamp(grain * 0.5 + fine * 0.6 - 0.1, 0.0, 1.0));
	float ripple = 0.5 + 0.5 * sin(world_pos.x * 1.3 + world_pos.z * 0.5 + broad * 9.0);
	vec3 dune = mix(sand_dark, sand_light, clamp(ripple * 0.35 * detail + grain * 0.35 + fine * 0.3 + 0.05, 0.0, 1.0));
	float sand_mask = smoothstep(0.35, 0.65, 1.0 - COLOR.a + (grain - 0.5) * 0.5);
	ALBEDO = mix(mix(moss, earth, soil_mask), dune, sand_mask) * mix(1.0, 0.55, COLOR.b) * mix(1.0, 0.72, wetness);
	ROUGHNESS = mix(0.95, 0.45, wetness);
	SPECULAR = 0.25;
}
