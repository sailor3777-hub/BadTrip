shader_type spatial;
// Стекло коллиматора. Марка светит точно по взгляду, куда летит пуля, и видна только сквозь стекло.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://weapons/view.gdshaderinc"

uniform vec3 mark : source_color = vec3(1.0, 0.015, 0.02);
uniform vec3 tint : source_color = vec3(0.25, 0.55, 0.9);
uniform float ring = 0.0; // радиус кольца вокруг точки (тангенс угла), 0: только точка
uniform float chevron = 0.0; // размер галочки под точкой, 0: без неё

void vertex() {
	float f = sign(PROJECTION_MATRIX[1][1]) / tan(radians(fov_override) * 0.5);
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	PROJECTION_MATRIX[0][0] = abs(f) / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = VIEW_DEPTH;
}

void fragment() {
	vec2 p = VERTEX.xy / -VERTEX.z;
	float px = max(fwidth(p.y), 0.00001);
	float r = length(p);
	float ink = 1.0 - smoothstep(0.0031, 0.0031 + px * 1.5, r);
	if (ring > 0.0) {
		float circle = 1.0 - smoothstep(0.0007, 0.0007 + px * 1.5, abs(r - ring));
		float ticks = (1.0 - smoothstep(0.0007, 0.0007 + px * 1.5, min(abs(p.x), abs(p.y)))) * step(ring, r) * step(r, ring * 1.28);
		ink = max(ink, max(circle, ticks));
	}
	if (chevron > 0.0) {
		float d = abs(p.y + 0.0075 + abs(p.x) * 0.9) * 0.743;
		ink = max(ink, (1.0 - smoothstep(0.0009, 0.0009 + px * 1.5, d)) * step(abs(p.x), chevron));
	}
	float halo = exp(-r * r / 0.00006) * 0.25;
	vec2 e = abs(UV * 2.0 - 1.0);
	float edge = smoothstep(0.7, 1.0, max(e.x, e.y));
	// Просветление: лёгкий оттенок, гуще к краю, и косой блик.
	float glare = smoothstep(0.10, 0.0, abs(UV.x + UV.y * 0.5 - 0.35)) * 0.05;
	float glass = 0.05 + edge * 0.16 + glare;
	ALBEDO = mix(tint * 0.5, mark * 1.5, clamp(ink + halo, 0.0, 1.0));
	ALPHA = clamp(max(glass, ink + halo), 0.0, 1.0);
}
