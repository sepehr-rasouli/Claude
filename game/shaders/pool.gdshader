shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
global uniform float night; global uniform float wetness;
void fragment() { float d = length(UV * 2.0 - 1.0); ALBEDO = vec3(1.0, 0.70, 0.40) * pow(max(0.0, 1.0 - d), 1.8) * 0.20 * night * (1.0 + wetness * 0.4); }
