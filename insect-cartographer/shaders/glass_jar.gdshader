shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Jar glass: nearly clear face on, bright where the wall turns away.

uniform vec3 tint : source_color = vec3(0.78, 0.92, 0.92);

void fragment() {
	float edge = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), 2.4);
	ALBEDO = tint;
	EMISSION = tint * edge * 0.18;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	ALPHA = mix(0.05, 0.62, edge);
}
