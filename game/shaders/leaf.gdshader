shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap; global uniform float sway; global uniform float autumn; global uniform float wetness; global uniform float snow;
uniform float evergreen = 0.0; varying float ph; varying float keep;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; ph = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 4375.5); float t = TIME * (1.1 + ph * 0.5) + ph * 20.0; float a = VERTEX.y * 0.012 * sway;
	VERTEX.x += sin(t) * a + sin(t * 3.1 + VERTEX.y * 2.0) * 0.03 * sway; VERTEX.z += cos(t * 0.8) * a + sin(t * 4.3 + VERTEX.x * 3.0) * 0.03 * sway; keep = UV2.y;
}
void fragment() {
	float au = autumn * (1.0 - evergreen); vec2 uv = UV; if (au > ph * 0.8 + 0.1) uv = fract(UV * 2.0) * 0.5 + 0.5; vec4 c = texture(tex, uv);
	if (!FRONT_FACING) NORMAL = -NORMAL; vec3 tint = mix(vec3(0.92, 1.0, 0.86), vec3(1.12, 1.0, 0.78), ph); ALBEDO = c.rgb * COLOR.rgb * tint * 1.15; ALBEDO = mix(ALBEDO, vec3(0.85), snow * 0.45); ROUGHNESS = mix(0.92, 0.5, wetness); SPECULAR = 0.12; BACKLIGHT = c.rgb * 0.16;
	ALPHA = c.a * step(max(0.0, (au - 0.75) * 3.2), keep); ALPHA_SCISSOR_THRESHOLD = 0.42;
}
