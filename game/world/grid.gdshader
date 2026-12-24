shader_type spatial;
// Сетка в метрах: мелкая клетка 1 м, крупная 4 м. По ней видно скорость и расстояния.

uniform vec3 base_color : source_color = vec3(0.05, 0.05, 0.07);
uniform vec3 line_color : source_color = vec3(0.1, 0.9, 0.85);
uniform float glow = 1.4;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float grid(vec2 uv, float width) {
	vec2 w = max(fwidth(uv), vec2(0.00001));
	vec2 d = abs(fract(uv - 0.5) - 0.5);
	vec2 a = 1.0 - smoothstep(vec2(width), vec2(width) + w * 1.5, d);
	// Вдали линии тоньше пикселя: гасим их, чтобы не рябило.
	a *= clamp(vec2(width * 2.0) / w, vec2(0.0), vec2(1.0));
	return max(a.x, a.y);
}

void fragment() {
	vec3 n = abs(wnormal);
	vec2 uv = wpos.xz;
	if (n.x > n.y && n.x > n.z) {
		uv = wpos.zy;
	} else if (n.z > n.y) {
		uv = wpos.xy;
	}
	float minor = grid(uv, 0.012);
	float major = grid(uv / 4.0, 0.008);
	float pulse = 0.8 + 0.2 * sin(TIME * 0.9 + wpos.x * 0.15 + wpos.z * 0.12 + wpos.y * 0.4);
	ALBEDO = base_color + line_color * minor * 0.12;
	ROUGHNESS = 0.38;
	METALLIC = 0.25;
	EMISSION = line_color * major * glow * pulse + line_color * minor * 0.05;
}
