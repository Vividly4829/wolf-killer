shader_type spatial;
render_mode cull_disabled;
// Projection follows the surveyed cabin axes and roof gradient so one scan
// can tile across the original individual boards and roof faces.
uniform sampler2D chalk : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chalk_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chalk_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D deck : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deck_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deck_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D slate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_r : repeat_enable, filter_linear_mipmap;
uniform mat4 cabin_inverse;
varying vec3 p;
varying vec3 n;

void vertex(){
	p=(cabin_inverse*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(mat3(cabin_inverse)*MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 normal=normalize(n);
	vec3 axis=abs(normal);
	vec3 base=COLOR.rgb;
	bool horizontal=axis.y>.54;
	bool roof=horizontal && base.r<.099 && p.y>1.92;
	bool white=base.r>.6 && base.g>.55;
	vec3 u=horizontal?vec3(1.,0.,0.):(axis.x>axis.z?vec3(0.,0.,1.):vec3(1.,0.,0.));
	vec3 v=horizontal?vec3(0.,0.,1.):vec3(0.,1.,0.);
	if(roof && axis.y<.98){
		u=normalize(cross(vec3(0.,1.,0.),normal));
		v=normalize(cross(normal,u));
	}
	vec2 uv=vec2(dot(p,u),dot(p,v));
	vec3 albedo;
	vec3 bump;
	float rough;
	if(roof) {
		uv/=3.0;
		albedo=mix(vec3(.115,.161,.203),texture(slate,uv).rgb,.34);
		bump=texture(slate_n,uv).rgb;
		rough=texture(slate_r,uv).r;
	} else if(white) {
		uv=uv.yx*vec2(.31,.34);
		albedo=mix(vec3(.805,.788,.706),texture(chalk,uv).rgb,.38)*(.78+.22*base);
		bump=texture(chalk_n,uv).grb;
		rough=texture(chalk_r,uv).r;
	} else {
		uv*=vec2(.69,.66);
		vec3 wood=texture(deck,uv).rgb;
		vec3 paint=OUTPUT_IS_SRGB?pow(max(base,vec3(.002)),vec3(.52)):base;
		albedo=mix(paint,paint*wood*1.87,.39);
		bump=texture(deck_n,uv).rgb;
		rough=texture(deck_r,uv).r;
	}
	float damp=1.-smoothstep(-.13,.285,p.y);
	vec2 relief=(bump.rg*2.-1.)*(roof?.29:.23);
	vec3 detail_normal=normalize(normal+u*relief.x+v*relief.y);
	NORMAL=normalize(mat3(VIEW_MATRIX)*transpose(mat3(cabin_inverse))*detail_normal)*(FRONT_FACING?1.:-1.);
	ALBEDO=albedo*(1.-damp*.19);
	ROUGHNESS=clamp(rough-.14*damp,.3,.9);
	SPECULAR=.17;
}
