// Общее для пистолета и перчаток: своя перспектива, шум и отражение неоновой комнаты.

uniform float fov_override = 52.0; // то же число в beretta_model.gd
const float VIEW_DEPTH = 0.35; // не втыкаться в стены

float hash(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Комната в отражении: бирюзовый пол, фиолетовые стены, тёплые лампы под потолком.
vec3 neon_room(vec3 dir, float blur) {
	float up = dir.y;
	float around = atan(dir.x, dir.z);
	float soft = 0.05 + blur * 0.5;
	float floor_part = smoothstep(soft, -soft, up + 0.05);
	float bars = smoothstep(0.75 - soft, 1.0, abs(sin(around * 4.0)));
	vec3 light = vec3(0.10, 0.75, 0.72) * floor_part * (0.10 + 0.35 * bars);
	light += vec3(0.42, 0.22, 1.0) * (1.0 - floor_part) * (0.12 + 0.4 * bars * smoothstep(0.9, 0.2, up));
	light += vec3(0.15, 0.95, 0.9) * exp(-pow((up + 0.06) / (0.05 + blur * 0.35), 2.0)) * 0.55;
	light += vec3(1.0, 0.72, 0.5) * pow(max(0.0, cos(around * 2.0 + 0.6)), 6.0) * exp(-pow((up - 0.62) / (0.12 + blur * 0.4), 2.0)) * 0.9;
	return light;
}
