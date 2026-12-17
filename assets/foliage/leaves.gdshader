shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform int season = 2;
uniform float wind_amount = .024;
varying vec3 crown_position;
void vertex() {
	crown_position = VERTEX;
	vec3 center = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * .65 + center.x * .31 + center.z * .21) * wind_amount * clamp(VERTEX.y + 1.0,.15,1.8);
}
void fragment() {
	if(season==3) discard;
	float shade=.88+.12*(sin(crown_position.x*6.0+crown_position.y*3.0)*.5+.5);
	float pigment=dot(COLOR.rgb,vec3(.3,.5,.2));
	vec3 autumn=mix(vec3(pigment),COLOR.rgb,.72);
	ALBEDO=autumn*shade*.58;
	if(season<2) ALBEDO=mix(vec3(.10,.22,.035),vec3(.24,.37,.09),pigment)*shade;
	ROUGHNESS=.95;
	SPECULAR=0.0;
	BACKLIGHT=ALBEDO*.18;
	EMISSION=ALBEDO*.045;
}
