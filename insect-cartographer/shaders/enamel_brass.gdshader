shader_type spatial;
// Lacquered bottle cap. COLOR.r blends brass (0) to enamel paint (1); wear
// lets brass show through along scuffs.

uniform vec3 enamel : source_color = vec3(0.74, 0.17, 0.13);
uniform vec3 enamel_ring : source_color = vec3(0.95, 0.87, 0.68);
uniform vec3 brass : source_color = vec3(0.80, 0.58, 0.24);
uniform float ring_inner = 7.6;
uniform float ring_outer = 9.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float r = length(local_pos.xz);
	float ring = smoothstep(ring_inner - 0.12, ring_inner + 0.12, r) * (1.0 - smoothstep(ring_outer - 0.12, ring_outer + 0.12, r));
	float scuff = sin(local_pos.x * 2.3 + sin(local_pos.z * 1.7) * 2.0) * sin(local_pos.z * 2.9 + 1.3);
	float worn = smoothstep(0.80, 0.97, scuff);
	float paint = COLOR.r * (1.0 - worn);
	ALBEDO = mix(brass, mix(enamel, enamel_ring, ring), paint);
	METALLIC = mix(0.75, 0.0, paint);
	ROUGHNESS = mix(0.38, 0.16, paint);
	SPECULAR = 0.55;
}
