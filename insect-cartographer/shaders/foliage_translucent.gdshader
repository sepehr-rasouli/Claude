shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Leaves, petals and fungus shelves: vertex colour with light leaking through.

uniform float translucency = 0.55;
uniform float roughness = 0.65;

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0001)), vec3(2.2));
	BACKLIGHT = ALBEDO * translucency;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
}
