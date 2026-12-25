shader_type spatial;
// Iridescent wing cases: hue shifts with view angle, darkens when wet.

uniform vec3 color_a : source_color = vec3(0.02, 0.50, 0.40);
uniform vec3 color_b : source_color = vec3(0.45, 0.78, 0.26);
uniform vec3 color_c : source_color = vec3(0.85, 0.45, 0.80);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(max(1.0 - facing, 0.0001), 2.2);
	float ridge = 0.5 + 0.5 * sin(local_pos.x * 26.0);
	vec3 col = mix(color_b, color_a, facing);
	col = mix(col, color_c, rim * 0.75);
	ALBEDO = col * mix(0.82, 1.0, ridge) * mix(1.0, 0.6, wetness);
	METALLIC = 0.45;
	ROUGHNESS = mix(0.30, 0.08, wetness);
	EMISSION = color_c * rim * 0.12 + color_b * 0.05;
	RIM = 0.4;
}
