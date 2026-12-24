shader_type spatial;
render_mode cull_disabled;
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D nrm : filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness; global uniform float night; varying vec3 lp; varying vec3 gn;
void vertex() { lp = VERTEX; gn = NORMAL; }
void fragment() {
	vec4 n = texture(nrm, UV); vec3 g = texture(noise_tex, lp.xz * 0.013 + lp.y * 0.021).rgb; float ao = dot(COLOR.rgb, vec3(0.333)); vec3 c = texture(alb, UV).rgb * vec3(1.0, 0.975, 0.93) * COLOR.rgb;
	c *= 0.84 + 0.26 * g.r; c *= mix(0.80, 1.0, smoothstep(0.0, 5.0, lp.y)); vec3 T = normalize(cross(vec3(0.0, 1.0, 0.001), gn)); vec3 B = cross(gn, T); vec2 d = (n.rg * 2.0 - 1.0) * 0.6; vec3 N = normalize(gn + T * d.x + B * d.y);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(N, 0.0)).xyz); if (!FRONT_FACING) NORMAL = -NORMAL; ALBEDO = c * mix(1.0, 0.8, wetness); ROUGHNESS = mix(0.55, 0.3, wetness); SPECULAR = 0.45; AO = ao; AO_LIGHT_AFFECT = 0.35;
	// architectural floodlighting from the plaza
	EMISSION = c * night * mix(vec3(1.0, 0.80, 0.55), vec3(0.75, 0.85, 1.0), smoothstep(8.0, 34.0, lp.y)) * (0.50 * exp(-lp.y * 0.028) + 0.10) * (0.35 + 0.65 * ao) * (0.72 - 0.28 * gn.y);
}
