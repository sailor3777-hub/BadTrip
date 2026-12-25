shader_type spatial;
// Поверхности грузового отсека. Развёртка считается от мировых координат и размеров коробки:
// бока берут свою текстуру, верх и рампы свою. col: цвет, в альфе свечение. dat: нормаль XY, шероховатость, металл.

uniform sampler2D side_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D side_dat : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D top_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D top_dat : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 side_tile = vec2(4.0);
uniform vec2 top_tile = vec2(4.0);
uniform bool side_fit = true; // целое число повторов на грань, чтобы ничего не обрезалось
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 top_tint : source_color = vec3(1.0);
uniform vec3 light_color : source_color = vec3(0.8, 0.93, 1.0);
uniform float light_power = 4.0;
uniform float edge_paint = 0.0; // ширина жёлтой каймы по краю верха, м
uniform float edge_wear = 0.0; // стёртые рёбра
uniform bool ceiling = false; // светильники горят через один
uniform bool deck_lines = false; // разметка вокруг траншеи и проезд
uniform float pulse = 0.0;

instance uniform vec3 box_min = vec3(0.0);
instance uniform vec3 box_size = vec3(1.0);

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
}

float box2(vec2 p, vec2 a, vec2 b) {
	vec2 d = abs(p - (a + b) * 0.5) - (b - a) * 0.5;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float band(float d, float half_width) {
	float w = fwidth(d) + 0.002;
	return 1.0 - smoothstep(half_width - w, half_width + w, abs(d));
}

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 a = abs(n);
	vec3 rel = wpos - box_min;
	bool top = a.y > 0.5;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec2 p; // метры вправо и вниз
	vec2 size = box_size.xz;
	if (top) {
		p = wpos.xz;
	} else if (a.x > a.z) {
		t = vec3(0.0, 0.0, -sign(n.x));
		size = box_size.zy;
		p = vec2(side_fit ? (n.x > 0.0 ? box_size.z - rel.z : rel.z) : t.z * wpos.z, side_fit ? rel.y : wpos.y);
	} else {
		t = vec3(sign(n.z), 0.0, 0.0);
		size = box_size.xy;
		p = vec2(side_fit ? (n.z > 0.0 ? rel.x : box_size.x - rel.x) : t.x * wpos.x, side_fit ? rel.y : wpos.y);
	}
	t = normalize(t - n * dot(t, n));
	vec3 b = cross(n, t);

	vec2 uv;
	vec4 col;
	vec4 dat;
	if (top) {
		uv = p / top_tile;
		col = texture(top_col, uv);
		dat = texture(top_dat, uv);
	} else {
		uv = side_fit ? p / size * max(round(size / side_tile), vec2(1.0)) : p / side_tile;
		uv.y = 1.0 - uv.y;
		col = texture(side_col, uv);
		dat = texture(side_dat, uv);
	}
	float glow = col.a;
	if (ceiling && top) {
		vec2 cell = floor(uv);
		if (mod(cell.x, 3.0) != 1.0 || mod(cell.y, 2.0) != 1.0) {
			col.rgb *= 1.0 - 0.92 * col.a; // погасшее стекло
			glow = 0.0;
		}
	}

	// Мелкое зерно вблизи и большие пятна вдали: повтор плитки не бросается в глаза.
	vec2 dp = top ? wpos.xz : vec2(wpos.x + wpos.z, wpos.y);
	vec3 fine = texture(detail, dp * 1.7).rgb;
	float big = texture(detail, dp.yx * 0.043).g * 0.6 + texture(detail, dp * 0.117).g * 0.4;
	// Цвет задаёт игра, но белые надписи, цветные наклейки и голый металл остаются своими.
	float hi = max(col.r, max(col.g, col.b));
	float lo = min(col.r, min(col.g, col.b));
	float own = max(max(smoothstep(0.45, 0.7, lo), smoothstep(0.2, 0.35, hi - lo)), dat.a * 0.85);
	vec3 paint = col.rgb * mix(top ? top_tint : tint, vec3(1.0), own);
	float rough = dat.b;
	float metal = dat.a;
	float lit = 1.0 - min(col.a, 1.0);
	paint = mix(col.rgb, paint, lit);
	float worn = fine.g * 0.5 + big * 0.5;

	if (top && deck_lines && n.y > 0.5) {
		float pit = min(box2(wpos.xz, vec2(-6.0, -13.0), vec2(6.0, -4.0)), box2(wpos.xz, vec2(5.0, -10.0), vec2(15.0, -7.0)));
		float hazard = band(pit - 0.24, 0.20);
		float lane = band(abs(wpos.x) - 4.6, 0.07) * step(-2.6, wpos.z) * step(wpos.z, 30.0);
		float keep = 1.0 - smoothstep(0.58, 0.70, worn + (fine.r - 0.5) * 0.3) * 0.85;
		float s = (wpos.x + wpos.z) / 0.32;
		float f = fwidth(s);
		float yellow = smoothstep(0.25 - f, 0.25 + f, abs(fract(s) - 0.5));
		paint = mix(paint, mix(vec3(0.012), vec3(0.62, 0.31, 0.015), yellow), hazard * keep);
		paint = mix(paint, vec3(0.55, 0.29, 0.02), lane * keep);
		metal *= 1.0 - max(hazard, lane) * keep;
	}
	vec3 far = box_size - rel;
	vec3 e = min(rel, far);
	if (top && edge_paint > 0.0) {
		float k = 1.0 - smoothstep(edge_paint - 0.006, edge_paint + 0.006, min(e.x, e.z));
		k *= 1.0 - smoothstep(0.55, 0.68, worn + (fine.r - 0.5) * 0.4) * 0.8;
		paint = mix(paint, vec3(0.62, 0.31, 0.015), k);
		metal *= 1.0 - k;
	}
	if (edge_wear > 0.0) {
		// Расстояние до ближайшего ребра: второе по величине из трёх.
		float d = max(min(e.x, e.y), min(max(e.x, e.y), e.z));
		float k = (1.0 - smoothstep(0.004, 0.035, d + (worn - 0.45) * 0.09)) * edge_wear;
		paint = mix(paint, vec3(0.30, 0.31, 0.32), k);
		metal = mix(metal, 1.0, k);
		rough = mix(rough, 0.35, k);
	}
	paint *= mix(1.0, 0.62 + 0.76 * big, lit) * mix(1.0, 0.88 + 0.24 * fine.r, lit);
	paint += fine.b * 0.03 * lit;

	ALBEDO = paint;
	ROUGHNESS = clamp(rough + (big - 0.5) * 0.35 + (fine.r - 0.5) * 0.12 - fine.b * 0.08, 0.2, 1.0);
	METALLIC = metal * 0.85;
	vec2 xy = dat.rg * 2.0 - 1.0;
	vec3 wn = t * xy.x + b * xy.y + n * sqrt(max(1.0 - dot(xy, xy), 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = light_color * glow * light_power * (1.0 - pulse * (0.5 + 0.5 * sin(TIME * 2.2)));
}
