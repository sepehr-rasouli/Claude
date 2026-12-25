shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Still pool: soft rings, and a raised bright lip where water climbs the stone.

uniform vec3 shallow : source_color = vec3(0.46, 0.74, 0.74);
uniform vec3 deep : source_color = vec3(0.10, 0.34, 0.40);
uniform float pool_radius = 10.0;
// Below 1 the ripples grow wider, for large water.
uniform float ripple_size = 1.0;
global uniform float ic_wind_time;
varying vec3 local_pos;

void vertex() {
	float edge = clamp(length(VERTEX.xz) / pool_radius, 0.0, 1.0);
	VERTEX.y += edge * edge * edge * 0.35 + sin(length(VERTEX.xz) * 1.5 * ripple_size - ic_wind_time * 2.0) * 0.04;
	local_pos = VERTEX;
}

void fragment() {
	float r = length(local_pos.xz) / pool_radius;
	float ripple = sin(local_pos.x * 1.9 * ripple_size + ic_wind_time * 1.4) * sin(local_pos.z * 2.3 * ripple_size - ic_wind_time * 1.1);
	vec3 tilt = (VIEW_MATRIX * vec4(ripple * 0.07, 0.0, ripple * 0.05, 0.0)).xyz;
	NORMAL = normalize(NORMAL + tilt);
	float fresnel = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), 3.0);
	float lip = smoothstep(0.86, 1.0, r);
	ALBEDO = mix(deep, shallow, clamp(r * r + fresnel * 0.6, 0.0, 1.0));
	EMISSION = shallow * (lip * 0.25 + fresnel * 0.18);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	ALPHA = mix(0.72, 0.92, fresnel);
}
