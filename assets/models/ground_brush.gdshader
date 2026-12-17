shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform int season=2;
varying float height;
void vertex() {
	height = clamp(.5 + VERTEX.y * .48, 0., 1.);
	vec3 origin=MODEL_MATRIX[3].xyz;
	VERTEX.x+=.036*sin(.95*TIME+.57*origin.x+.12*origin.z+VERTEX.y)*height;
}
void fragment(){
	vec3 c = COLOR.rgb;
	float value = dot(c,vec3(.27,.6,.13));
	vec3 autumn = vec3(.43,.295,.078) * (.38 + value*2.1);
	vec3 winter = mix(vec3(.18,.12,.09),vec3(.58,.62,.64),smoothstep(.31,.96,height));
	ALBEDO = (season==2 ? autumn : season==3 ? winter : c)*(.62+.38*height);
	if (!FRONT_FACING) NORMAL=-NORMAL;
	BACKLIGHT = ALBEDO*.24;
	EMISSION = ALBEDO*.055;
	ROUGHNESS=.92;
}
