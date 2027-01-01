shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled;
// Pearl thread. UV.x runs along the span, UV.y across the ribbon.

uniform vec3 base_color : source_color = vec3(0.94, 0.95, 0.99);
uniform float span_mm = 40.0;
uniform float preview : hint_range(0.0, 1.0) = 0.0;
global uniform float ic_wind_time;

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.35, 1.0, across);
	float glint_wave = max(sin(UV.x * span_mm * 0.9 - ic_wind_time * 1.6), 0.0001);
	float glint = pow(glint_wave, 18.0);
	float dash = mix(1.0, step(0.45, fract(UV.x * span_mm * 0.35 - ic_wind_time * 0.5)), preview);
	vec3 pearl = mix(vec3(0.80, 0.90, 1.0), vec3(1.0, 0.88, 0.96), 0.5 + 0.5 * sin(UV.x * 21.0));
	ALBEDO = base_color * pearl;
	EMISSION = base_color * (0.18 + 0.55 * glint);
	ROUGHNESS = 0.3;
	ALPHA = clamp(core * 1.2, 0.0, 1.0) * dash * mix(0.92, 0.6, preview);
}
