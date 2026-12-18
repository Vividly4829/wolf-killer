shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float daylight=0.0;
uniform float cloud_cover=.4;
uniform sampler2D ocean_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 world_position;
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 p=world_position.xz;
	float swell=sin(dot(p,vec2(.085,.12))+TIME*.27);
	float ripple=sin(dot(p,vec2(.62,-.38))-TIME*.91);
	float cross=cos(dot(p,vec2(.21,.87))+TIME*.68);
	float distant=1.0-smoothstep(35.0,180.0,length(VERTEX));
	vec3 normal=normalize(vec3(swell*.09+ripple*.075*distant,1.0,cross*.065*distant-swell*.055));
	vec2 wind_a=texture(ocean_normal,p*.0625+vec2(TIME*.007,TIME*.003)).rg*2.0-1.0;
	vec2 wind_b=texture(ocean_normal,p*.13+vec2(-TIME*.004,TIME*.006)).rg*2.0-1.0;
	normal=normalize(normal+vec3(wind_a.x+wind_b.x*.43,0,wind_a.y+wind_b.y*.43)*mix(.14,.42,distant));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0)).xyz);
	float variation=.5+.5*swell;
	ALBEDO=mix(vec3(.018,.045,.058),vec3(.034,.078,.084),variation);
	ROUGHNESS=mix(.16,.30,cloud_cover)+.07*(1.0-distant);
	METALLIC=0.0;
	SPECULAR=.55;
	// Sky reflection and the actual directional light provide highlights. No
	// opaque painted ripple stripes, transparency, or extra screen passes.
}
