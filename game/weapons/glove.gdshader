shader_type spatial;
// Перчатка: кожа на сегментах, эластичная ткань на сгибах, жёсткие накладки со светящейся полосой.

#include "res://weapons/view.gdshaderinc"

uniform int part = 0; // 0 кожа, 1 ткань, 2 накладки
uniform vec3 glow_color : source_color = vec3(0.1, 0.94, 0.85);
uniform float glow = 1.7;

varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
	float f = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov_override) * 0.5);
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	PROJECTION_MATRIX[0][0] = abs(f) / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = VIEW_DEPTH;
}

float hide(vec3 p) { // зерно кожи
	return noise(p * 900.0) * 0.6 + noise(p * 2100.0) * 0.4;
}

void fragment() {
	float grime = noise(rest * 45.0) * 0.6 + noise(rest * 140.0) * 0.4;
	vec3 light = vec3(0.0);
	float bump = 0.0;
	if (part == 0) {
		bool sleeve = abs(rest.x) < 0.735;
		if (sleeve) { // рукав: плотная ткань
			vec2 w = vec2(rest.x, rest.y + rest.z) * 420.0;
			float fade = clamp(1.4 - max(fwidth(w.x), fwidth(w.y)), 0.0, 1.0);
			bump = (sin(w.x * 3.14159 + floor(w.y) * 3.14159) * 0.5 + 0.5) * fade;
			ALBEDO = vec3(0.013, 0.0135, 0.019) * (0.7 + 0.5 * bump) * (0.7 + 0.6 * grime);
			ROUGHNESS = 0.88;
			SPECULAR = 0.25;
		} else {
			bump = hide(rest);
			ALBEDO = vec3(0.016, 0.015, 0.018) * (0.65 + 0.5 * bump) * (0.75 + 0.5 * grime);
			ROUGHNESS = 0.50 + 0.18 * grime;
			SPECULAR = 0.3;
		}
	} else if (part == 1) {
		float ribs = sin(abs(rest.x) * 3800.0) * 0.5 + 0.5;
		ALBEDO = vec3(0.007, 0.0075, 0.010) * (0.6 + 0.8 * ribs);
		ROUGHNESS = 0.8;
		SPECULAR = 0.25;
	} else if (UV2.x > 0.5) {
		ALBEDO = vec3(0.01);
		ROUGHNESS = 0.2;
		float core = 1.0 - 0.45 * smoothstep(0.5, 1.0, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
		light = glow_color * glow * core * (1.0 - UV2.y * 0.8);
	} else {
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float chip = smoothstep(0.03, -0.01, edge + (grime - 0.5) * 0.10) * (1.0 - UV2.y);
		ALBEDO = mix(vec3(0.036, 0.038, 0.048) * (0.75 + 0.5 * grime), vec3(0.2, 0.21, 0.24), chip * 0.6);
		SPECULAR = 0.35;
		METALLIC = mix(0.15, 0.6, chip);
		ROUGHNESS = mix(0.52 + 0.15 * grime, 0.38, chip);
	}
	vec3 dir = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	light += neon_room(dir, ROUGHNESS) * (0.03 * (1.0 - ROUGHNESS) + rim * 0.16);
	EMISSION = light;
}
