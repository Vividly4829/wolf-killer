shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
uniform sampler2D smoke_noise : repeat_enable, filter_linear_mipmap;

void vertex() {
	// Keep each wisp facing its own split-screen camera and let it expand
	// with the particle's scale, independent of the shooter's later motion.
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*size,INV_VIEW_MATRIX[1]*size,INV_VIEW_MATRIX[2]*size,MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 drift = vec2(.057,.024)*TIME;
	float n = texture(smoke_noise, UV * .83 - drift).r;
	float curls = texture(smoke_noise, UV * 1.7 + drift*1.3 + n*.25).r;
	float mass = clamp(.66*n + .34*curls,0.,1.);
	float edge = 1.0 - smoothstep(.06,.91, dot(q,q)+.43*(mass-.5));
	ALBEDO = mix(vec3(.33,.35,.38),vec3(.81,.81,.77),mass);
	ALPHA = COLOR.a * edge * smoothstep(.25,.83,mass);
}
