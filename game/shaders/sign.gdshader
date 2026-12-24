shader_type spatial;
render_mode cull_disabled;
// Road signs: 0 direction atlas, 1 street plates, 4 posts and wires
uniform sampler2D dirs : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic; global uniform float night;
varying flat float k;
void vertex() { k = floor(UV2.x + 0.5); }
void fragment() { vec3 c = COLOR.rgb; ROUGHNESS = 0.55; if (k == 0.0) { c = texture(dirs, UV).rgb; EMISSION = c * night * 0.32; } else if (k == 1.0) { c = texture(plates, UV).rgb; EMISSION = c * night * 0.2; } ALBEDO = c; }
