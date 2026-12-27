shader_type spatial;
render_mode cull_disabled; // пряди и воротник тонкие, видны с обеих сторон
// Девушки-киборги (look 3 и 4): живая голова из Rocketbox, железо на ней, волосы, костюм.
// Рисунок костюма считается по точке тела в позе покоя.
// Виды поверхности (UV2.x): см. tools/bake_girl.gd.

uniform int part = 0; // 0 и 1 кисти от манекена, 2 костюм и железо, 3 голова, 4 волосы и ресницы
uniform int look = 3;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D spec_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

instance uniform vec4 glow_color = vec4(1.0, 0.2, 0.05, 1.0);
instance uniform float glow = 1.5;
instance uniform float flash = 0.0;
instance uniform float dissolve = 0.0;

varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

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

// Шум, который вдали гаснет к середине, чтобы не рябило.
float fine(vec3 p) {
	vec3 w = fwidth(p);
	return mix(noise(p), 0.5, clamp(max(w.x, max(w.y, w.z)) - 0.4, 0.0, 1.0));
}

float weave(vec3 p, float scale) {
	vec2 w = vec2(p.x + p.y, p.x - p.y + p.z) * scale;
	return 0.5 + 0.25 * (sin(w.x * 3.14159) + sin(w.y * 3.14159)) * clamp(1.0 - fwidth(w.x), 0.0, 1.0);
}

float line(float d, float half) {
	float w = min(fwidth(d) + 0.0001, 0.004); // на границе зон d прыгает: без предела там пунктир
	return 1.0 - smoothstep(half - w * 0.5, half + w, abs(d));
}

float near(float v, float at, float reach) {
	return smoothstep(reach, 0.0, abs(v - at));
}

// Светлота, как она выглядит в картинке.
float shown(vec3 c) {
	return pow(dot(c, vec3(0.3, 0.55, 0.15)), 0.4545);
}

// Где на картинке волос лежат ресницы: четыре дужки.
float lashes(vec2 uv) {
	vec4 boxes[4] = {vec4(0.450, 0.090, 0.532, 0.146), vec4(0.370, 0.142, 0.456, 0.196), vec4(0.528, 0.162, 0.614, 0.214), vec4(0.796, 0.232, 0.888, 0.290)};
	float found = 0.0;
	for (int i = 0; i < 4; i++) {
		found = max(found, step(boxes[i].x, uv.x) * step(boxes[i].y, uv.y) * step(uv.x, boxes[i].z) * step(uv.y, boxes[i].w));
	}
	return found;
}

// Пятно-овал на развёртке головы.
float spot(vec2 uv, vec2 at, vec2 size) {
	return smoothstep(1.15, 0.85, length((uv - at) / size));
}

// Перекраска в платину: пряди остаются, потому что светлота берётся из картинки.
vec3 platinum(vec3 c) {
	return vec3(0.56, 0.47, 0.33) * clamp(0.30 + 3.6 * shown(c), 0.0, 1.45);
}

// Рельеф по высоте h (м) без касательных.
vec3 bumped(vec3 n, vec3 pos, float h) {
	vec3 sx = dFdx(pos);
	vec3 sy = dFdy(pos);
	vec3 r1 = cross(sy, n);
	vec3 r2 = cross(n, sx);
	float det = dot(sx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - g);
}

void fragment() {
	bool white = look == 4;
	int kind = int(UV2.x + 0.5);
	if (part < 2) {
		kind = abs(rest.x) < 0.752 ? 8 : 2; // кисти киборга от манекена
	}
	float grime = noise(rest * 38.0) * 0.6 + noise(rest * 110.0) * 0.4;
	float ax = abs(rest.x);
	vec3 light = vec3(0.0);
	float height = 0.0; // рельеф ткани
	float rim_scale = 1.0;
	SPECULAR = 0.4;
	ROUGHNESS = 0.6;
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.4;

	if (part == 3) { // голова: фотокожа
		vec3 c = texture(albedo_tex, UV).rgb;
		float lum = shown(c);
		float face = spot(UV, vec2(0.5, 0.33), vec2(0.13, 0.15));
		float hair_mask = smoothstep(0.34, 0.20, lum) * step(UV.y, 0.62) * (1.0 - face);
		float brows = max(spot(UV, vec2(0.433, 0.249), vec2(0.052, 0.016)), spot(UV, vec2(0.567, 0.249), vec2(0.052, 0.016)));
		float lips = spot(UV, vec2(0.498, 0.408), vec2(0.047, 0.022)) * smoothstep(0.02, 0.09, c.r - c.g);
		float eyeball = step(UV.x, 0.36) * step(0.85, UV.y);
		float skin = (1.0 - hair_mask) * step(UV.y, 0.85);
		if (white) {
			c = mix(c, mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.80) * 1.06, skin); // кожа бледнее
			c = mix(c, c * vec3(1.02, 0.80, 0.82), lips);
			// Брови светлее, но видимые: пепельно-русые.
			c = mix(c, vec3(0.20, 0.14, 0.085), brows * smoothstep(0.66, 0.44, lum));
			c = mix(c, platinum(c), hair_mask);
		} else {
			c = mix(c, c * vec3(0.78, 0.42, 0.52), lips);
			c = mix(c, c * vec3(0.75, 0.75, 0.82), hair_mask);
		}
		ALBEDO = c;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.7;
		float shine = texture(spec_tex, UV).r;
		ROUGHNESS = clamp(0.82 - shine * 0.7, 0.38, 0.85);
		SPECULAR = 0.32 * (1.0 - 0.6 * hair_mask);
		rim_scale = 0.35 * (1.0 - 0.85 * hair_mask); // на волосах контур выглядит пластиком
		if (eyeball > 0.5) { // правый глаз камера: чёрное яблоко и горящее кольцо
			if (rest.x < 0.0) {
				float r = length(UV - vec2(0.262, 0.933));
				ALBEDO = vec3(0.006);
				NORMAL_MAP = vec3(0.5, 0.5, 1.0);
				ROUGHNESS = 0.05;
				light = glow_color.rgb * (line(r - 0.0145, 0.0035) * 4.0 + smoothstep(0.0075, 0.003, r) * 3.0 + 0.15);
				light = mix(light, vec3(2.5), smoothstep(0.004, 0.0015, r) * 0.6);
			} else {
				ROUGHNESS = 0.08;
				SPECULAR = 0.5;
				light = ALBEDO * 0.06; // живой блеск в тени глазницы
			}
		}
	} else if (part == 4) { // пряди волос и ресницы
		vec4 c = texture(albedo_tex, UV);
		float mip = textureQueryLod(albedo_tex, UV).x;
		ALPHA = c.a * (1.0 + max(mip, 0.0) * 0.25);
		ALBEDO = lashes(UV) > 0.5 ? c.rgb * 0.6 : (white ? platinum(c.rgb) : c.rgb * vec3(0.75, 0.75, 0.82));
		ROUGHNESS = 0.62;
		SPECULAR = 0.12;
		rim_scale = 0.06;
	} else if (kind == 15) { // железо на лице
		float d = UV2.y;
		ALBEDO = (white ? vec3(0.34, 0.36, 0.40) : vec3(0.10, 0.11, 0.135)) * (0.85 + 0.3 * grime);
		// Расшивка на скуле и вокруг глаза.
		float groove = max(line(rest.y - 1.668 + rest.x * 0.25, 0.0005), line(length(vec2(rest.x + 0.0317, (rest.y - 1.6857) * 1.7)) - 0.024, 0.0005));
		groove = max(groove, line(rest.z - 0.040 - (rest.y - 1.69) * 0.5, 0.0005));
		ALBEDO *= 1.0 - 0.75 * groove;
		METALLIC = 0.8;
		ROUGHNESS = 0.34;
		ALBEDO = mix(ALBEDO, vec3(0.012), line(d, 0.0010));
		light = glow_color.rgb * line(d - 0.0036, 0.0005) * 1.8;
		rim_scale = 0.4;
	} else if (kind == 14) { // сегменты воротника
		float a = atan(rest.x, rest.z + 0.012);
		float gap = line((fract(a * 8.0 / 6.28318 + 0.5) - 0.5) * 0.04, 0.0008);
		ALBEDO = (white ? vec3(0.36, 0.38, 0.42) : vec3(0.09, 0.10, 0.125)) * (0.85 + 0.3 * grime) * (1.0 - 0.8 * gap);
		METALLIC = 0.8;
		ROUGHNESS = 0.32;
	} else if (kind == 8) { // механика суставов
		ALBEDO = vec3(0.13, 0.14, 0.16) * (0.75 + 0.5 * grime) * (1.0 - 0.6 * line(fract(rest.y * 55.0) - 0.5, 0.12));
		METALLIC = 0.85;
		ROUGHNESS = 0.3;
	} else if (kind == 1) { // огонёк
		ALBEDO = vec3(0.01);
		ROUGHNESS = 0.2;
		light = glow_color.rgb * glow * (1.0 - 0.45 * smoothstep(0.55, 1.0, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0));
	} else if (kind == 0) { // накладные панели
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		vec3 coat = white ? vec3(0.60, 0.62, 0.66) : vec3(0.030, 0.032, 0.042);
		ALBEDO = coat * (0.9 + 0.2 * grime) * (1.0 - 0.75 * UV2.y) * (1.0 - 0.55 * line(edge - 0.11, 0.008) * (1.0 - UV2.y));
		METALLIC = white ? 0.1 : 0.45;
		ROUGHNESS = 0.34;
		SPECULAR = 0.5;
	} else { // костюм: матовая ткань, глянцевые вставки, швы
		float body = step(ax, 0.17) * step(0.90, rest.y) * step(rest.y, 1.44);
		float arm = step(0.20, ax) * step(1.2, rest.y);
		float leg = step(rest.y, 0.90);
		float waist = 0.040 + 0.20 * abs(rest.y - 1.12);
		// Расстояния до границ вставок: бока, кокетка, внешняя сторона бедра, плечи.
		float side_d = body > 0.5 ? ax - waist - 0.016 : -1.0;
		float yoke_d = step(rest.y, 1.47) * step(ax, 0.2) > 0.5 ? rest.y - 1.335 + ax * 0.45 : -1.0;
		float thigh_d = leg > 0.5 && rest.y > 0.52 ? ax - 0.105 - (0.80 - rest.y) * 0.06 : -1.0;
		float shoulder_d = arm > 0.5 ? 0.355 - ax : -1.0;
		float gloss = max(max(smoothstep(-0.0008, 0.0008, side_d), smoothstep(-0.0008, 0.0008, yoke_d)),
			max(smoothstep(-0.0008, 0.0008, thigh_d), smoothstep(-0.0008, 0.0008, shoulder_d)));
		gloss = max(gloss, smoothstep(0.452, 0.448, rest.y) * step(0.12, rest.y) * step(0.0, rest.z)); // передок голенищ
		float groove = line(side_d, 0.0014);
		groove = max(groove, line(rest.y - 1.19 - ax * 0.35, 0.0014) * body);
		groove = max(groove, line(rest.y - 0.985 + ax * 0.55, 0.0016) * step(ax, 0.17));
		groove = max(groove, line(yoke_d, 0.0014));
		groove = max(groove, line(ax - 0.176 - (1.44 - rest.y) * 0.30, 0.0016) * step(1.34, rest.y)); // пройма
		groove = max(groove, max(line(ax - 0.355, 0.0016), line(ax - 0.585, 0.0016)) * arm);
		groove = max(groove, max(line(rest.y - 0.70 + (ax - 0.089) * 0.5, 0.0016), line(rest.y - 0.45 - rest.z * 0.4, 0.0016)) * leg);
		groove = max(groove, max(line(thigh_d, 0.0014), line(ax - 0.089, 0.0010) * step(0.0, rest.z) * step(rest.y, 0.47) * step(0.12, rest.y)));
		groove = max(groove, line(rest.x, 0.0010) * step(rest.z, -0.02) * step(0.93, rest.y) * step(rest.y, 1.40)); // молния по спине
		// Строчка по обе стороны главных швов.
		float stitch = max(max(line(abs(side_d) - 0.006, 0.0006), line(abs(yoke_d) - 0.006, 0.0006)),
			max(line(abs(thigh_d) - 0.006, 0.0006), line(abs(rest.y - 0.985 + ax * 0.55) - 0.007, 0.0006) * step(ax, 0.17)));
		float dash = clamp(sin((rest.y + rest.x * 0.7) * 1100.0) * 3.0, 0.0, 1.0);
		stitch *= mix(dash, 0.5, clamp(fwidth(rest.y) * 300.0, 0.0, 1.0));
		float knit = weave(rest, 420.0);
		vec3 cloth = white ? vec3(0.42, 0.44, 0.49) : vec3(0.020, 0.021, 0.027);
		cloth *= (0.62 + 0.76 * knit) * (0.90 + 0.2 * grime);
		vec3 insert = white ? vec3(0.56, 0.58, 0.63) : vec3(0.006, 0.006, 0.009);
		vec3 suit = mix(cloth, insert, gloss);
		suit = mix(suit, white ? vec3(0.22, 0.24, 0.28) : vec3(0.085, 0.09, 0.11), stitch);
		float width = white ? 0.0028 : 0.0020;
		float d_body = mix(1.0, ax - waist, body);
		float d_leg = mix(1.0, rest.z + 0.004, step(0.089, ax) * leg * step(0.13, rest.y));
		float d_arm = mix(1.0, rest.z + 0.066, arm * step(1.445, rest.y) * step(ax, 0.73));
		float glows = max(line(d_body, width), max(line(d_leg, width), line(d_arm, width)));
		float channel = max(line(d_body, width * 2.6), max(line(d_leg, width * 2.6), line(d_arm, width * 2.6)));
		ALBEDO = mix(suit, white ? vec3(0.05, 0.055, 0.07) : vec3(0.06, 0.065, 0.085), max(groove, white ? channel : 0.0));
		ALBEDO = mix(ALBEDO, vec3(0.01), glows);
		ROUGHNESS = mix(white ? 0.68 : 0.78, white ? 0.36 : 0.30, gloss);
		SPECULAR = mix(0.20, 0.48, gloss);
		rim_scale = 0.7;
		light = glow_color.rgb * glow * (white ? 1.4 : 0.9) * glows;
		height = -groove * 0.0008 + (knit - 0.5) * 0.00022 * (1.0 - gloss) + stitch * 0.00025;
	}
	NORMAL = bumped(NORMAL, VERTEX, height);
	// Контур, чтобы фигура читалась на тёмном фоне.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 edge_light = white ? vec3(0.04, 0.07, 0.12) : vec3(0.09, 0.12, 0.24);
	light += edge_light * rim * rim_scale * (1.0 - dissolve);
	light = mix(light, vec3(1.0, 0.75, 0.65), flash * 0.35);
	if (dissolve > 0.0) {
		float n = noise(rest * 26.0) * 0.7 + noise(rest * 70.0) * 0.3;
		float left = n - dissolve * 1.05;
		if (left < 0.0) {
			discard;
		}
		light += vec3(1.0, 0.15, 0.7) * smoothstep(0.09, 0.0, left) * 6.0;
	}
	EMISSION = light;
}
