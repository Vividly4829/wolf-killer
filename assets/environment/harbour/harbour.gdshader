shader_type spatial;
render_mode cull_disabled;
// Imported cabinet and pier fittings store a finish index on UV.x. Scene
// instances share the same maps, projected in metres across adjoining boards.
uniform sampler2D siding: source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siding_n: hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siding_r: filter_linear_mipmap, repeat_enable;
uniform sampler2D oak: source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_n: hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_r: filter_linear_mipmap, repeat_enable;
uniform sampler2D patina: source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D patina_n: hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D patina_r: filter_linear_mipmap, repeat_enable;
uniform vec3 finish : source_color = vec3(1.);
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 axis=abs(n);
	bool top=axis.y>=max(axis.x,axis.z);
	vec2 coord=top?p.xz:(axis.z>axis.x?p.xy:p.zy);
	vec3 base=OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(.0001)),vec3(.454545)) : COLOR.rgb;
	base*=finish;
	float metal=0.;
	float rough=.74;
	vec3 bump=vec3(0.,0.,1.);
	float relief=.0;
	int kind=int(round(UV.x*8.));
	if (kind==1 || kind==2) {
		vec2 uv=kind==1?coord*vec2(.69,1.53):coord*.63;
		vec3 tex=kind==1?texture(oak,uv).rgb:texture(siding,uv).rgb;
		bump=2.*(kind==1?texture(oak_n,uv).rgb:texture(siding_n,uv).rgb)-1.;
		rough=kind==1?texture(oak_r,uv).r:texture(siding_r,uv).r;
		base*=kind==1?mix(vec3(.78,.655,.56),tex*1.35,.4):mix(vec3(.87),vec3(dot(tex,vec3(.48,.85,.29))),.43);
		relief=.36;
	} else if (kind==3 || kind==4) {
		vec2 uv=coord*1.66;
		vec3 corrosion=texture(patina,uv).rgb;
		metal=kind==3?.72:.32;
		bump=texture(patina_n,uv).rgb*2.-1.;
		rough=.24+.43*texture(patina_r,uv).r;
		base=mix(base,corrosion,.22)*(.83+.49*corrosion.g);
		relief=.47;
	} else if (kind==6) {
		float stripe=smoothstep(.05,.93,fract(coord.x*.87+.042*sin(coord.y*1.5)));
		base=mix(vec3(.029,.042,.044),vec3(.234,.285,.318),stripe);
		rough=.12;metal=.38;
	} else if(kind==7) {
		EMISSION=base*vec3(.93,.57,.22)*(.82+.11*sin(TIME*4.4)+.053*cos(TIME*9.8));
		rough=.17;
	}
	vec3 normal=normalize(n);
	vec3 u=axis.x>max(axis.y,axis.z)?vec3(0.,0.,1.):vec3(1.,0.,0.);
	vec3 v=top?vec3(0.,0.,1.):vec3(0.,1.,0.);
	NORMAL=normalize(mat3(VIEW_MATRIX)*(normal+relief*(bump.x*u+bump.y*v)))*(FRONT_FACING?1.:-1.);
	ALBEDO=clamp(base,vec3(.004),vec3(.93));
	METALLIC=metal;
	ROUGHNESS=clamp(rough,.135,.93);
	SPECULAR=.39;
}
