shader_type canvas_item;
// Aged paper with fibres, foxing and darkened edges.

uniform vec3 paper : source_color = vec3(0.93, 0.87, 0.72);
uniform vec3 stain : source_color = vec3(0.72, 0.58, 0.36);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float blotch = noise(UV * 5.0) * 0.6 + noise(UV * 13.0) * 0.4;
	float fibre = noise(UV * vec2(260.0, 40.0)) * 0.5 + noise(UV * vec2(50.0, 300.0)) * 0.5;
	vec2 e = min(UV, 1.0 - UV);
	float edge = 1.0 - smoothstep(0.0, 0.09, min(e.x, e.y) + (blotch - 0.5) * 0.04);
	vec3 col = mix(paper, stain, smoothstep(0.55, 0.95, blotch) * 0.35 + edge * 0.45);
	COLOR = vec4(col * (0.96 + 0.08 * fibre), 1.0);
}
