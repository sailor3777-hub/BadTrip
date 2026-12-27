shader_type spatial;
render_mode cull_disabled; // волосы, ресницы и поля шляпы видны с обеих сторон
// Ковбойша: фототекстуры Rocketbox и своё снаряжение. Вспышка, растворение и контур как у остальных бойцов.

uniform int part = 0; // 0 тело, 1 голова, 2 волосы и ресницы, 3 шляпа, пряжка и сапоги
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D spec_tex : hint_default_black, filter_linear_mipmap;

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

void fragment() {
	float alpha = 1.0;
	if (part < 2) {
		float shine = texture(spec_tex, UV).r;
		ALBEDO = texture(albedo_tex, UV).rgb;
		if (part == 1 && rest.z < -0.135) { // чёрная резинка хвоста торчала из-под шляпы: прячем под цвет волос
			float dark = smoothstep(0.045, 0.015, dot(ALBEDO, vec3(0.3, 0.55, 0.15)));
			ALBEDO = mix(ALBEDO, vec3(0.30, 0.17, 0.065) * (0.8 + 0.4 * noise(rest * vec3(900.0, 120.0, 120.0))), dark);
		}
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		ROUGHNESS = clamp(0.82 - shine * 0.7, 0.35, 0.85);
		SPECULAR = 0.35;
	} else if (part == 2) {
		vec4 c = texture(albedo_tex, UV);
		// Вдали мелкие пряди не должны редеть: прозрачность усиливается с уровнем копии.
		vec2 size = UV * vec2(textureSize(albedo_tex, 0));
		float level = max(0.0, 0.5 * log2(max(dot(dFdx(size), dFdx(size)), dot(dFdy(size), dFdy(size)))));
		alpha = c.a * (1.0 + level * 0.25);
		ALBEDO = c.rgb;
		ROUGHNESS = 0.75;
		SPECULAR = 0.15;
	} else {
		int kind = int(UV2.x + 0.5); // см. tools/bake_cowgirl.gd
		float grime = noise(rest * 45.0) * 0.6 + noise(rest * 160.0) * 0.4;
		if (kind == 5) { // кожа сапог, шнурок на шляпе
			ALBEDO = vec3(0.115, 0.048, 0.020) * (0.65 + 0.7 * grime);
			float stitch = rest.y < 0.30 && rest.y > 0.12 ? smoothstep(0.004, 0.0015, abs(rest.y - 0.215 - 0.035 * abs(fract(rest.x * 14.0 + 0.25) * 2.0 - 1.0))) : 0.0;
			ALBEDO = mix(ALBEDO, vec3(0.42, 0.27, 0.12), stitch * 0.6);
			ROUGHNESS = 0.45;
			SPECULAR = 0.4;
		} else if (kind == 8) { // латунь
			ALBEDO = vec3(0.55, 0.40, 0.17) * (0.8 + 0.4 * grime);
			METALLIC = 0.9;
			ROUGHNESS = 0.35;
		} else if (rest.y > 1.0) { // фетр
			ALBEDO = vec3(0.19, 0.11, 0.050) * (0.78 + 0.44 * grime);
			ROUGHNESS = 0.92;
			SPECULAR = 0.2;
		} else { // подошвы и каблуки
			ALBEDO = vec3(0.030, 0.018, 0.012) * (0.8 + 0.4 * grime);
			ROUGHNESS = 0.7;
		}
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	// Контур, чтобы фигура читалась на тёмном фоне.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 light = vec3(0.07, 0.05, 0.035) * rim * (part == 2 ? 0.3 : 1.0) * (1.0 - dissolve);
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
