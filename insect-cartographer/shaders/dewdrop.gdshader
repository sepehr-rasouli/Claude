shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;
// Water bead: clear centre, bright rim, sun caustic at the shaded base.

uniform vec3 deep_color : source_color = vec3(0.30, 0.58, 0.62);
uniform vec3 rim_color : source_color = vec3(0.90, 0.98, 1.0);
uniform float wobble = 0.03;
global uniform float ic_wind_time;

void vertex() {
	VERTEX += NORMAL * sin(ic_wind_time * 3.7 + VERTEX.y * 2.5 + VERTEX.x * 1.9) * wobble;
}

void fragment() {
	// NORMAL and VIEW are both view-space here.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(max(1.0 - facing, 0.0001), 2.6);
	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float below = clamp(0.5 - 0.5 * dot(NORMAL, up_view), 0.0, 1.0);
	ALBEDO = mix(deep_color, rim_color, fresnel);
	EMISSION = rim_color * (0.22 * fresnel + 0.20 * below * below);
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	ALPHA = clamp(0.34 + 0.6 * fresnel, 0.0, 0.95);
}
