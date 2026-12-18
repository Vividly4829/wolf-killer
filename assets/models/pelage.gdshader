shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D nap : repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 n=normalize(NORMAL);
	vec3 fibre=texture(nap,UV*vec2(4.2,8.25)).rgb-.5;
	float value=texture(nap,UV*.93).g-.5;
	float grazing=pow(1.-abs(dot(n,VIEW)),3.);
	vec3 base=OUTPUT_IS_SRGB?pow(max(COLOR.rgb,vec3(.00001)),vec3(.45455)):COLOR.rgb;
	float hair=smoothstep(.135,.31,dot(base,vec3(.3,.6,.1)));
	base*=.81+hair*(fibre.x*.59+fibre.y*.35+value*.32);
	NORMAL=normalize(n+hair*fibre.z*.13*vec3(.37,.87,.22));
	ALBEDO=base;
	ROUGHNESS=mix(.28,.81+fibre.x*.19,hair);
	RIM=(.125+.12*grazing)*hair;
	RIM_TINT=.84;
	SPECULAR=mix(.57,.24,hair);
}
