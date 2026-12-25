shader_type sky;
// Soft out-of-focus garden: bright sky, warm horizon, blurred hedge line.

uniform vec3 top_color : source_color = vec3(0.42, 0.62, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.88, 0.70);
uniform vec3 hedge_color : source_color = vec3(0.40, 0.50, 0.28);
uniform float haze = 0.4;

void sky() {
	float h = EYEDIR.y;
	float up = pow(max(h, 0.0001), 0.55);
	vec3 col = mix(horizon_color, top_color, clamp(up * 1.15, 0.0, 1.0));
	float a = atan(EYEDIR.x, EYEDIR.z);
	float hedge = 0.12 + 0.045 * sin(a * 3.0 + 0.7) + 0.03 * sin(a * 7.0 + 2.1) + 0.015 * sin(a * 17.0);
	float blur = 0.10;
	col = mix(mix(hedge_color, horizon_color, haze), col, smoothstep(hedge - blur, hedge + blur, h));
	if (LIGHT0_ENABLED) {
		float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0001);
		col += LIGHT0_COLOR * (0.22 * pow(sun, 7.0) + 0.75 * pow(sun, 90.0) * (1.0 - haze * 0.6));
	}
	COLOR = col;
}
