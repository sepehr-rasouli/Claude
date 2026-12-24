shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Low-beam footprint on the road: UV.x runs away from the car. Spot lights alone vanish at this grazing angle on a phone.
uniform float power = 0.0; global uniform float wetness;
void fragment() {
	float d = UV.x; float s = (UV.y - 0.5) * 2.0; float w = mix(0.30, 0.95, smoothstep(0.0, 0.7, d));
	float a = exp(-pow(s / w, 2.0) * 3.0) * smoothstep(0.02, 0.16, d) * pow(1.0 - d, 1.5) * (1.0 - smoothstep(0.8, 1.0, abs(s)));
	ALBEDO = vec3(1.0, 0.90, 0.74) * a * power * mix(0.34, 0.24, wetness);
}
