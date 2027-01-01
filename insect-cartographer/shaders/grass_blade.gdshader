shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// MultiMesh blades. UV.y is 0 at the root and 1 at the tip. COLOR carries the
// per-instance tint. Instances must be uniformly scaled.

uniform float sway_amount = 2.4;
uniform float player_push = 2.2;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float motion_scale = 1.0;
global uniform vec2 ic_wind_dir;
global uniform float ic_wind_strength;
global uniform float ic_wind_time;
global uniform vec3 ic_player_pos;
global uniform vec3 ic_camera_pos;

// Mirrors WindSystem.sample_wind_raw().
vec2 wind_at(vec3 pos) {
	vec2 d = ic_wind_dir;
	float phase = dot(pos.xz, d);
	float gust = 0.55 + 0.30 * sin(ic_wind_time * 1.10 - phase * 0.045) + 0.15 * sin(ic_wind_time * 2.70 - phase * 0.110 + 1.7);
	float cross_gust = 0.18 * sin(ic_wind_time * 1.90 + pos.x * 0.07 - pos.z * 0.05);
	return (d * gust + vec2(-d.y, d.x) * cross_gust) * ic_wind_strength;
}

void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	vec3 root = MODEL_MATRIX[3].xyz;
	// Lay down whatever stands between the lens and the beetle.
	vec2 sight = ic_player_pos.xz - ic_camera_pos.xz;
	float along = clamp(dot(root.xz - ic_camera_pos.xz, sight) / max(dot(sight, sight), 0.01), 0.0, 1.0);
	float clear = distance(root.xz, ic_camera_pos.xz + sight * along);
	VERTEX *= mix(0.12, 1.0, smoothstep(2.2, 5.5, clear));
	float s2 = max(dot(m[0], m[0]), 0.0001);
	float bend = UV.y * UV.y;
	vec2 wind = wind_at(root) * sway_amount * motion_scale;
	float flutter = sin(ic_wind_time * 6.0 + root.x * 1.7 + root.z * 2.3) * 0.25 * motion_scale * ic_wind_strength;
	vec3 offset = vec3(wind.x + flutter, 0.0, wind.y - flutter) * bend;
	vec2 away = root.xz - ic_player_pos.xz;
	float dist = max(length(away), 0.001);
	float push = (1.0 - smoothstep(0.0, 6.0, dist)) * (1.0 - smoothstep(4.0, 12.0, abs(ic_player_pos.y - root.y)));
	offset.xz += away / dist * push * player_push * bend;
	offset.y -= dot(offset.xz, offset.xz) * 0.035;
	// World offset back to local space: for uniform scale s, inverse(m) is
	// transpose(m) / s^2, far cheaper per vertex than inverse(mat3) on mobile.
	VERTEX += (transpose(m) * offset) / s2;
	// Bias toward straight up so distant blades do not shimmer.
	NORMAL = normalize(mix(NORMAL, transpose(m) * vec3(0.0, 1.0, 0.0) / sqrt(s2), 0.65));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float tip = UV.y;
	vec3 col = COLOR.rgb * mix(0.38, 1.12, tip);
	float vein = 1.0 - smoothstep(0.0, 0.10, abs(UV.x - 0.5));
	ALBEDO = col * (1.0 + 0.16 * vein) * mix(1.0, 0.82, wetness);
	BACKLIGHT = col * vec3(0.55, 0.60, 0.25) * tip;
	ROUGHNESS = mix(0.72, 0.22, wetness);
	SPECULAR = mix(0.25, 0.6, wetness);
}
