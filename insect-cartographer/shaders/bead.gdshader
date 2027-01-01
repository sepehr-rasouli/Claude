shader_type spatial;
// Pigment beads: they turn and bob on their own, one after the other.

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float own = home.x * 0.7 + home.z * 1.3;
	float turn = mod(TIME * 2.0 + own, TAU);
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xz = spin * VERTEX.xz;
	NORMAL.xz = spin * NORMAL.xz;
	VERTEX.y += 0.25 * sin(TIME * 2.4 + own);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.15;
	EMISSION = vec3(0.022, 0.017, 0.013) + COLOR.rgb * 0.06;
}
