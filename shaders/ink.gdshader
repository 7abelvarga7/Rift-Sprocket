shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normals : hint_normal_roughness_texture, repeat_disable, filter_nearest;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	// Perspective reverse Z is affine in reciprocal view depth. Its second
	// difference vanishes across a flat sloping floor, even near the horizon.
	float z = texture(depth_tex, uv).r;
	vec3 n = texture(normals, uv).rgb * 2.0 - 1.0;
	float edge = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 d = i == 0 ? vec2(px.x, 0.0) : vec2(0.0, px.y);
		float a = texture(depth_tex, uv + d).r;
		float b = texture(depth_tex, uv - d).r;
		vec3 na = texture(normals, uv + d).rgb * 2.0 - 1.0;
		vec3 nb = texture(normals, uv - d).rgb * 2.0 - 1.0;
		float gap = abs(a + b - 2.0 * z) / max(max(z, max(a,b)), 0.000001);
		float crease = max(1.0-dot(n,na), 1.0-dot(n,nb));
		edge = max(edge, max(step(0.024, gap), step(0.44, crease) * step(0.000001, z)));
	}
	ALBEDO = vec3(0.004, 0.003, 0.008);
	ALPHA = edge;
}
