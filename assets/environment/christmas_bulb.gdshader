shader_type spatial;
render_mode unshaded;

void fragment() {
	float core = pow(max(dot(normalize(NORMAL), VIEW), 0.0), 3.0);
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.96, 0.76), 0.57 * core);
}
