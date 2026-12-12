shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// ArrayMesh stores vertex colors in linear space. Use a single sun-facing band.
void fragment() {
	vec3 sun = mat3(VIEW_MATRIX) * normalize(vec3(-0.45, 0.83, 0.34));
	vec3 n = normalize(NORMAL);
	float lit = step(-0.09, dot(n, sun));
	ALBEDO = COLOR.rgb * mix(vec3(0.73, 0.78, 0.86), vec3(1.0), lit);
}
