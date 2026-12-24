shader_type sky;
render_mode use_half_res_pass;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); uniform vec3 zenith : source_color = vec3(0.2, 0.4, 0.7); uniform vec3 horizon : source_color = vec3(0.7); uniform vec3 glow : source_color = vec3(1.0, 0.7, 0.4); uniform vec3 cloud_col : source_color = vec3(1.0); uniform vec3 cloud_dark : source_color = vec3(0.5); uniform float cover = 0.3; uniform float smog = 0.3; uniform float stars = 0.0; uniform float sun_power = 1.0;
void sky() {
	vec3 d = normalize(EYEDIR); float y = max(d.y, 0.0); vec3 c = mix(horizon, zenith, pow(smoothstep(0.0, 0.75 + smog * 0.3, y), 0.55)); float mu = max(dot(d, sun_dir), 0.0);
	c += glow * (pow(mu, 6.0) * 0.22 + pow(mu, 48.0) * 0.35) * sun_power; c += glow * exp(-y * 9.0) * pow(max(dot(normalize(d.xz + 1e-4), normalize(sun_dir.xz + 1e-4)), 0.0), 3.0) * 0.30 * sun_power;
	if (stars > 0.01) { vec2 p = d.xz / (0.25 + d.y) * 90.0; float h = fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); c += vec3(step(0.9965, h) * smoothstep(0.35, 0.0, length(fract(p) - 0.5))) * stars * smoothstep(0.08, 0.5, y) * 0.8; }
	if (d.y > 0.015) { vec2 p = d.xz / (d.y + 0.12); float t = TIME * 0.0016; vec3 a = texture(noise_tex, p * 0.10 + t).rgb; vec3 b = texture(noise_tex, p * 0.31 - t * 1.7).rgb; vec3 e = texture(noise_tex, p * 0.93 + t).rgb; float n = a.g * 0.58 + b.b * 0.30 + e.b * 0.16; float k = smoothstep(1.0 - cover * 0.95 - 0.10, 1.0 - cover * 0.95 + 0.20, n + 0.24);
		vec2 s = sun_dir.xz * 0.05; float n2 = texture(noise_tex, (p + s * 3.0) * 0.10 + t).g; float lit = clamp(0.55 + (a.g - n2) * 3.0 + (1.0 - k) * 0.5, 0.0, 1.0); vec3 cc = mix(cloud_dark, cloud_col, lit) + glow * pow(mu, 8.0) * 0.5 * (1.0 - k * 0.6) * sun_power; c = mix(c, cc, k * smoothstep(0.015, 0.22, d.y) * 0.93); }
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) { float s = smoothstep(0.99990, 0.99996, dot(d, sun_dir)); c += glow * s * 18.0 * sun_power * (1.0 - cover * 0.8); }
	if (d.y < 0.0) c = mix(c, horizon * 0.72, smoothstep(0.0, -0.12, d.y)); COLOR = c;
}
