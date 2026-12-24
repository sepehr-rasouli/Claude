shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment() { vec2 p = abs(UV * 2.0 - 1.0); vec2 q = max(p - vec2(0.62, 0.45), 0.0) / vec2(0.38, 0.55); ALBEDO = vec3(0.0); ALPHA = 0.74 * pow(clamp(1.0 - length(q), 0.0, 1.0), 1.4); }
