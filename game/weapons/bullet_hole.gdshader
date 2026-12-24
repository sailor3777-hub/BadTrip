shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float heat = 0.0;
instance uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float edge = 1.0 + 0.12 * sin(a * 5.0 + seed) + 0.08 * sin(a * 9.0 - seed * 2.0);
	float r = length(p) / edge;
	float core = 1.0 - smoothstep(0.26, 0.34, r);
	float ring = smoothstep(0.24, 0.34, r) * (1.0 - smoothstep(0.36, 0.52, r));
	float soot = (1.0 - smoothstep(0.3, 0.95, r)) * 0.65;
	ALBEDO = vec3(0.004) + ring * vec3(0.13);
	ROUGHNESS = 0.9;
	EMISSION = vec3(1.0, 0.32, 0.05) * (ring + core * 0.5) * heat * 6.0;
	ALPHA = clamp(core + ring + soot, 0.0, 1.0);
}
