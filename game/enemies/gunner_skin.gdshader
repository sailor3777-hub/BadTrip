shader_type spatial;
// Броня стрелка. Узор считается по точке тела в позе покоя, поэтому не плывёт при движении.

uniform int part = 0; // 0 костюм, 1 суставы, 2 пластины, 3 свет на оружии, 4 оружие
uniform vec3 paint : source_color = vec3(0.60, 0.55, 0.68);

// Чья внешность, Body.Kind: 0 стрелок, 1 Оптимус (белые панели, чёрный глянец), 2 спецназовец (чёрная форма, балаклава).
// Девушек (3 и дальше) красят girl_skin.gdshader и cowgirl_skin.gdshader, здесь от них только пистолет.
uniform int look = 0;

instance uniform vec4 glow_color = vec4(1.0, 0.2, 0.05, 1.0);
instance uniform float glow = 1.5;
instance uniform float flash = 0.0;
instance uniform float dissolve = 0.0;

varying vec3 rest;

void vertex() {
	rest = part < 3 ? CUSTOM0.xyz : VERTEX;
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

// Плетение ткани: 0..1, вдали гаснет, чтобы не рябило.
float weave(vec3 p, float scale) {
	vec2 w = vec2(p.x + p.y, p.x - p.y + p.z) * scale;
	return 0.5 + 0.25 * (sin(w.x * 3.14159) + sin(w.y * 3.14159)) * clamp(1.0 - fwidth(w.x), 0.0, 1.0);
}

void fragment() {
	bool optimus = look == 1;
	bool spetsnaz = look == 2;
	float grime = noise(rest * 38.0) * 0.6 + noise(rest * 110.0) * 0.4;
	vec3 light = vec3(0.0);
	int kind = int(UV2.x + 0.5); // у спецназовца: см. tools/bake_spetsnaz.gd
	if (spetsnaz && part < 3 && !(part == 2 && kind == 1)) {
		if (part < 2) {
			kind = abs(rest.x) > 0.70 ? 5 : 2; // кисти в перчатках, остальное под формой
		}
		SPECULAR = 0.35;
		if (kind == 0) { // кордура: жилет, подсумки, стропы
			ALBEDO = vec3(0.058, 0.060, 0.064) * (0.6 + 0.8 * weave(rest, 420.0)) * (0.75 + 0.5 * grime);
			ROUGHNESS = 0.8;
		} else if (kind == 2) { // форма
			ALBEDO = vec3(0.011, 0.0115, 0.014) * (0.7 + 0.6 * weave(rest, 300.0)) * (0.7 + 0.6 * grime);
			ROUGHNESS = 0.9;
		} else if (kind == 3) { // шлем: матовая краска
			ALBEDO = vec3(0.036, 0.038, 0.042) * (0.8 + 0.4 * grime);
			ROUGHNESS = 0.5;
			SPECULAR = 0.5;
		} else if (kind == 4) {
			// Прорезь и глазницы: те же числа, что в bake_spetsnaz.gd.
			float slit = pow(pow(abs(rest.x) / 0.062, 4.0) + pow(abs(rest.y - 1.7085) / 0.0215, 4.0), 0.25) - 1.0;
			if (slit > 0.0 || rest.z < 0.0) {
				float knit = 0.5 + 0.5 * sin(rest.y * 2600.0) * clamp(1.0 - fwidth(rest.y * 800.0), 0.0, 1.0);
				ALBEDO = vec3(0.024, 0.024, 0.028) * (0.6 + 0.8 * knit) * (0.8 + 0.4 * grime);
				ALBEDO *= mix(1.0, 0.45, smoothstep(0.10, 0.06, slit) * step(0.0, rest.z)); // подгиб по краю
				ROUGHNESS = 0.95;
			} else {
				vec2 e = vec2(abs(rest.x) - 0.0315, rest.y - 1.708);
				e.y -= e.x * 0.10;
				float lid = abs(e.y) - 0.0045 * (1.0 - pow(min(abs(e.x) / 0.0145, 1.0), 2.0)); // миндаль между веками
				if (lid < 0.0 && abs(e.x) < 0.0145) {
					discard;
				}
				vec3 skin = vec3(0.50, 0.30, 0.215) * (0.86 + 0.28 * grime);
				skin = mix(skin, vec3(0.42, 0.18, 0.13), 0.35 * smoothstep(0.012, 0.0, lid)); // веки краснее
				float brow_y = e.y - 0.0135 + abs(e.x + 0.004) * 0.12;
				float hair = smoothstep(0.0032, 0.0012, abs(brow_y)) * smoothstep(0.021, 0.015, abs(e.x)) * (0.65 + 0.35 * noise(rest * vec3(900.0, 300.0, 300.0)));
				skin = mix(skin, vec3(0.035, 0.022, 0.016), hair);
				skin = mix(skin, vec3(0.03, 0.015, 0.012), smoothstep(0.0013, 0.0003, lid) * (e.y > 0.0 ? 1.0 : 0.45) * step(abs(e.x), 0.0155)); // ресницы
				skin *= mix(0.45, 1.0, smoothstep(0.0, -0.18, slit)); // тень от ткани
				ALBEDO = skin;
				ROUGHNESS = 0.55;
			}
		} else if (kind == 5) { // кожа и резина: перчатки, берцы, щитки
			ALBEDO = vec3(0.017, 0.017, 0.019) * (0.75 + 0.5 * grime);
			ROUGHNESS = 0.46;
			SPECULAR = 0.5;
		} else if (kind == 6) { // надписи
			ALBEDO = vec3(0.62, 0.64, 0.66) * (0.8 + 0.4 * grime);
			ROUGHNESS = 0.7;
		} else { // глаза
			float r = length(vec2(abs(rest.x) - 0.0315, rest.y - 1.708));
			vec3 iris = mix(vec3(0.10, 0.20, 0.28), vec3(0.25, 0.42, 0.52), smoothstep(0.0055, 0.0025, r));
			ALBEDO = mix(iris, vec3(0.42, 0.39, 0.37), smoothstep(0.0052, 0.0060, r));
			ALBEDO = mix(vec3(0.004), ALBEDO, smoothstep(0.0021, 0.0026, r));
			ALBEDO *= 1.0 - 0.45 * smoothstep(0.0005, 0.0060, rest.y - 1.708); // тень века
			ROUGHNESS = 0.08;
			SPECULAR = 0.6;
		}
	} else if (optimus && part == 2 && (UV2.x < 0.5 || UV2.x > 1.5)) {
		if (UV2.x < 0.5) { // литой белый корпус, стык темнеет к краю
			ALBEDO = mix(vec3(0.74, 0.75, 0.77), vec3(0.05), UV2.y) * (0.97 + 0.03 * grime);
			ROUGHNESS = 0.3;
			CLEARCOAT = 0.6;
			CLEARCOAT_ROUGHNESS = 0.12;
		} else if (UV2.x < 2.5) { // лицо: чёрное стекло
			ALBEDO = vec3(0.006, 0.006, 0.008);
			ROUGHNESS = 0.06;
			SPECULAR = 0.7;
		} else { // приводы
			ALBEDO = vec3(0.10, 0.10, 0.115) * (0.85 + 0.3 * grime);
			METALLIC = 0.8;
			ROUGHNESS = 0.36;
		}
	} else if (optimus && part < 2) {
		ALBEDO = vec3(0.022, 0.022, 0.026) * (0.85 + 0.3 * grime);
		ROUGHNESS = 0.6;
	} else if (part == 0) {
		// Плотный костюм: мелкое плетение.
		vec2 w = vec2(rest.x + rest.y, rest.x - rest.y + rest.z) * 260.0;
		float weave = 0.5 + 0.25 * (sin(w.x * 3.14159) + sin(w.y * 3.14159)) * clamp(1.0 - fwidth(w.x), 0.0, 1.0);
		ALBEDO = vec3(0.045, 0.042, 0.06) * (0.7 + 0.6 * weave) * (0.75 + 0.5 * grime);
		ROUGHNESS = 0.78;
		SPECULAR = 0.35;
	} else if (part == 1) {
		// Гофра на суставах, в канавках тлеет свет.
		float along = abs(rest.x) > 0.2 && rest.y > 1.2 ? rest.x : rest.y;
		float r = sin(along * 520.0);
		ALBEDO = vec3(0.02, 0.018, 0.026) * (1.3 + r * 0.5);
		ROUGHNESS = 0.55;
		light = glow_color.rgb * glow * 0.10 * smoothstep(0.2, -0.9, r);
	} else if (part == 3) {
		ALBEDO = vec3(0.01);
		light = glow_color.rgb * glow;
	} else if (part == 4) {
		ALBEDO = vec3(0.075, 0.07, 0.09) * (0.7 + 0.6 * grime);
		METALLIC = 0.6;
		ROUGHNESS = 0.38;
	} else if (UV2.x > 0.5) {
		ALBEDO = vec3(0.01);
		ROUGHNESS = 0.2;
		float core = 1.0 - 0.45 * smoothstep(0.55, 1.0, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
		light = glow_color.rgb * glow * core * (1.0 - UV2.y * 0.8);
	} else {
		// Крашеный металл: сколы краски по краям, потёртости.
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float chip = smoothstep(0.075, 0.0, edge + (grime - 0.5) * 0.09) * (1.0 - UV2.y);
		float seam = smoothstep(0.012, 0.0, abs(edge - 0.13)) * (1.0 - UV2.y);
		vec3 coat = paint * (0.72 + 0.5 * grime);
		ALBEDO = mix(coat, vec3(0.16, 0.14, 0.18), chip * 0.8) * (1.0 - seam * 0.7);
		METALLIC = mix(0.35, 0.85, chip);
		ROUGHNESS = mix(0.42 + 0.2 * grime, 0.3, chip);
	}
	// Контур, чтобы фигура читалась на тёмном фоне.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 edge_light = vec3(0.32, 0.16, 0.62) * (optimus ? 0.2 : 0.55);
	if (spetsnaz) {
		edge_light = vec3(0.05, 0.06, 0.085);
	} else if (look == 3) {
		edge_light = vec3(0.09, 0.12, 0.24);
	} else if (look == 4) {
		edge_light = vec3(0.04, 0.07, 0.12);
	} else if (look == 5) {
		edge_light = vec3(0.09, 0.065, 0.045);
	}
	light += edge_light * rim * (1.0 - dissolve);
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
