shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Pollen and rain. Each speck has a home in INSTANCE_CUSTOM and wraps inside a
// box around the beetle, so a small pool always surrounds it and the processor
// never touches them.

uniform vec3 box = vec3(70.0, 34.0, 70.0);
uniform vec3 center;
uniform vec3 travel;
uniform float clock;
uniform float drift = 1.0;
// Zero for round specks that face the lens, or the streak of a rain drop.
uniform vec3 streak = vec3(0.0);
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec3 home = INSTANCE_CUSTOM.xyz;
	vec3 wander = vec3(sin(clock * 0.5 + home.y) * 2.0, sin(clock * 0.37 + home.x) * 1.6, cos(clock * 0.43 + home.z) * 2.0) * drift;
	vec3 at = center + mod(home + travel + wander - center + box * 0.5, box) - box * 0.5;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float size = INSTANCE_CUSTOM.w;
	float tall = length(streak);
	if (tall > 0.0) {
		vec3 along = streak / tall;
		right = normalize(cross(along, INV_VIEW_MATRIX[2].xyz));
		up = along * tall;
	}
	vec3 world = at + (right * VERTEX.x + up * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	// Fog and depth still need the place in view space.
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	float edge = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb;
	ALPHA = tint.a * clamp(1.0 - edge, 0.0, 1.0);
}
