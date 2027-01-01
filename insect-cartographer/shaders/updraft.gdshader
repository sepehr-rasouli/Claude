shader_type spatial;
render_mode unshaded, shadows_disabled;
// Warm specks that climb in a spiral. INSTANCE_CUSTOM.x and .y are two random
// numbers of their own.

uniform float radius = 7.0;
uniform float height = 60.0;
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.42, 0.75);

void vertex() {
	float own = INSTANCE_CUSTOM.x;
	float u = fract(TIME * 0.22 * (0.7 + 0.6 * own) + own * 7.0);
	float angle = own * TAU + u * 7.0;
	float r = radius * (0.35 + 0.55 * INSTANCE_CUSTOM.y);
	float size = 0.95 * min(u * 9.0, 1.0) * (1.0 - u * u);
	VERTEX = VERTEX * vec3(size, size * 3.0, size) + vec3(cos(angle) * r, u * height, sin(angle) * r);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
