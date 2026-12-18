shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform int season = 2;
uniform float wind_amount = .024;
uniform bool use_photograph=false;
uniform sampler2D photographed_leaf : source_color,filter_linear_mipmap_anisotropic;
varying vec3 crown_position;
void vertex() {
	crown_position = VERTEX;
	vec3 center = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * .65 + center.x * .31 + center.z * .21) * wind_amount * clamp(VERTEX.y + 1.0,.15,1.8);
}
void fragment() {
	if(season==3) discard;
	vec4 photo=texture(photographed_leaf,UV);
	if(use_photograph && photo.a<.4) discard;
	float shade=.88+.12*(sin(crown_position.x*6.0+crown_position.y*3.0)*.5+.5);
	float pigment=dot(COLOR.rgb,vec3(.3,.5,.2));
	vec3 autumn=mix(vec3(pigment),COLOR.rgb,.72);
	ALBEDO=autumn*shade*.58;
	if(season<2) ALBEDO=mix(vec3(.10,.22,.035),vec3(.24,.37,.09),pigment)*shade;
	if(use_photograph) {
		float value=smoothstep(.16,.43,dot(photo.rgb,vec3(.25,.6,.15)));
		vec3 paint=season==2 ? mix(vec3(.28,.076,.025),vec3(.77,.341,.047),value) : mix(vec3(.038,.131,.087),vec3(.211,.322,.116),value);
		ALBEDO=mix(paint,photo.rgb,.14)*shade;
	}
	ROUGHNESS=.95;
	SPECULAR=0.0;
	BACKLIGHT=ALBEDO*.18;
	EMISSION=ALBEDO*.045;
}
