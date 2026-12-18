shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float twilight=0.;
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
	normal=normalize(normal+vec3(wind_a.x+wind_b.x*.43,0,wind_a.y+wind_b.y*.43)*mix(.045,.12,distant));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0)).xyz);
	float variation=.5+.5*swell;
	float breaks=sin(p.y*5.7+p.x*1.71+1.52*ripple+TIME*.38)+wind_a.g*.63+cross*.37;
	float line=smoothstep(1.03,1.25,breaks)*distant*smoothstep(-.36,.62,wind_b.x+ripple)*.63;
	vec3 paint=mix(vec3(.018,.09,.132),vec3(.046,.216,.252),smoothstep(.21,.76,variation));
	vec3 foam=mix(vec3(.242,.465,.514),vec3(.84,.466,.247),twilight);
	ALBEDO=mix(paint,foam,line*.54);
	EMISSION=paint*.16+line*foam*(.105+.094*daylight);
	ROUGHNESS=mix(.49,.65,cloud_cover)+.07*(1.0-distant);
	METALLIC=0.0;
	SPECULAR=.19;
}
