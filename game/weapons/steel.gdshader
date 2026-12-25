shader_type spatial;
// Металл и пластик пистолета: воронение, стёртое по кромкам, и неон в отражении.

#include "res://weapons/view.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.1);
uniform float rough = 0.4;
uniform float metal = 0.6;
uniform float wear = 1.0; // насколько стёрты кромки
uniform float grain = 0.0; // волокна дерева
uniform float brushed = 0.0; // штрихи вдоль ствола
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;

varying vec3 rest;

void vertex() {
	rest = VERTEX * 1000.0;
	float f = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov_override) * 0.5);
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	PROJECTION_MATRIX[0][0] = abs(f) / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = VIEW_DEPTH;
}

void fragment() {
	float grime = noise(rest * 0.23) * 0.6 + noise(rest * 1.1) * 0.4;
	float lines = noise(vec3(rest.x * 7.0, rest.y * 7.0, rest.z * 0.25)) - 0.5;
	// Воронение сходит с кромок пятнами.
	float bare = wear * smoothstep(0.62, 1.05, COLOR.r * 0.72 + (noise(rest * 0.14) * 0.6 + noise(rest * 0.5) * 0.4 - 0.5) * 0.7);
	ALBEDO = mix(paint * (0.82 + 0.36 * grime), vec3(0.46, 0.47, 0.5), bare * 0.55);
	float fibre = noise(vec3(rest.x * 0.5, rest.y * 0.5 + noise(rest * 0.03) * 3.0, rest.z * 0.02));
	ALBEDO *= mix(1.0, 0.45 + 1.0 * fibre, grain);
	METALLIC = mix(metal, 0.95, bare);
	ROUGHNESS = clamp(mix(rough + (grime - 0.5) * 0.16, 0.26, bare) + lines * brushed, 0.08, 1.0);
	vec3 dir = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float edge_on = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 room = neon_room(dir, ROUGHNESS);
	EMISSION = room * mix(vec3(0.05), ALBEDO, METALLIC) * (1.0 - ROUGHNESS * 0.6) * 0.9 + room * edge_on * 0.22 * (1.0 - ROUGHNESS * 0.7);
	EMISSION += glow * glow_power;
}
