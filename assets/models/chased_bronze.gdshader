shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void fragment(){
	vec3 metal=OUTPUT_IS_SRGB?pow(max(COLOR.rgb,vec3(.0001)),vec3(.45455)):COLOR.rgb;
	vec3 pit=texture(grain,UV*vec2(15.,17.)).rgb-.5;
	vec3 scale=texture(grain,UV.yx*vec2(8.,-10.)).rgb-.5;
	float tarnish=smoothstep(.01,.26,pit.g+scale.g);
	float edge=smoothstep(.42,.8,metal.r);
	ALBEDO=mix(metal,vec3(.137,.163,.135),tarnish*.68*(1.-edge))*(.91+pit.r*.58+scale.r*.4);
	ROUGHNESS=clamp(.53+pit.r*.34+tarnish*.2-edge*.22,.26,.84);
	METALLIC=.76-.27*tarnish;
	NORMAL=normalize(NORMAL+vec3(pit.b,scale.b,.0)*.43);
}
