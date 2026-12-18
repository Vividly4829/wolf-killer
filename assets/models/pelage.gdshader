shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D nap : repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 n=normalize(NORMAL);
	vec3 tuft=texture(nap,UV*vec2(1.71,2.96)).rgb-.5;
	vec3 fibre=texture(nap,UV*vec2(4.2,8.25)+tuft.gb*.049).rgb-.5;
	fibre+=tuft*.44;
	float value=texture(nap,UV*.93).g-.5;
	float grazing=pow(1.-abs(dot(n,VIEW)),3.);
	vec3 base=OUTPUT_IS_SRGB?pow(max(COLOR.rgb,vec3(.00001)),vec3(.45455)):COLOR.rgb;
	float hair=smoothstep(.086,.208,dot(base,vec3(.3,.6,.1)));
	base*=.76+hair*(fibre.x*.31+fibre.y*.37+value*.29+.086*(smoothstep(-.04,.04,tuft.y)-.5));
	NORMAL=normalize(n+hair*fibre.z*.16*vec3(.37,.87,.22));
	ALBEDO=base;
	ROUGHNESS=mix(.28,.81+fibre.x*.19,hair);
	RIM=(.155+.18*grazing)*hair;
	RIM_TINT=.84;
	SPECULAR=mix(.49,.145,hair);
}
