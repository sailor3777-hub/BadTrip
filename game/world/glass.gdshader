shader_type spatial;
// Бронестекло: почти прозрачное, чуть холодное, с косым бликом.
render_mode blend_mix, depth_draw_never, cull_back;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = wpos.x * 0.55 + wpos.y * 0.8;
	float streak = smoothstep(0.55, 1.0, sin(s * 2.1)) * 0.7 + smoothstep(0.93, 1.0, sin(s * 5.3 + 1.7));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.45, 0.68, 0.85);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = vec3(0.35, 0.6, 0.85) * streak * 0.035;
	ALPHA = clamp(0.06 + streak * 0.035 + rim * 0.25, 0.0, 0.4);
}
