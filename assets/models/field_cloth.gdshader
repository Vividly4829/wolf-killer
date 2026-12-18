shader_type spatial;
render_mode cull_back;

uniform vec3 coat : source_color;
uniform vec3 complexion : source_color;
uniform sampler2D textile_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hide_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 dyed = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(0.0)),vec3(.4545)) : COLOR.rgb;
	int kind = int(round(UV.x * 8.0));
	// Band-limit the weave to avoid moire on distant and split-screen figures.
	vec2 fabric = vec2(local_point.x + local_point.z, local_point.y) * 1110.0;
	float detail = 1.0 - smoothstep(.65, 3.0, length(fwidth(fabric)));
	float weave = sin(fabric.x + sin(fabric.y)) * sin(fabric.y) * detail;
	vec2 finish_uv = vec2(local_point.x + .71 * local_point.z, local_point.y) * 5.5;
	vec4 finish = texture(textile_detail,finish_uv);
	if (kind == 1) {
		vec2 textile = vec2(local_point.x+.7*local_point.z,local_point.y);
		float relief = 1.0 - smoothstep(.01,.035,length(fwidth(textile)));
		float crease = sin(94.0*textile.y + 2.47*sin(17.5*textile.x+8.1*textile.y));
		float patina = sin(51.1*textile.x+41.0*textile.y)*sin(43.0*textile.y-24.1*textile.x);
		dyed *= coat * 1.07;
		dyed *= 1.0 + weave*.035 + relief*(crease*.022 + patina*.025) + (finish.b-.5)*.16;
		NORMAL = normalize(NORMAL + relief*vec3((finish.r-.5)*.22,(finish.g-.5)*.22,0.0));
	} else if (kind == 2) {
		dyed *= complexion;
		finish = texture(skin_detail,finish_uv*1.6);
	} else if (kind == 4) {
		finish = texture(hide_detail,finish_uv);
		dyed *= 1.0 + (finish.b-.5)*.22;
		NORMAL = normalize(NORMAL+vec3((finish.r-.5)*.15,(finish.g-.5)*.15,0.0));
	} else if (kind == 3) {
		finish = texture(hide_detail,finish_uv*2.0);
		dyed *= 1.0+(finish.b-.5)*.08;
	} else if (kind == 5) {
		vec2 snow_uv=vec2(local_point.x+.63*local_point.z,local_point.y+.31*local_point.z)*3.4;
		finish=texture(snow_detail,snow_uv);
		float grain=1.0-smoothstep(.02,.07,length(fwidth(snow_uv)));
		dyed*=.96+(finish.b-.5)*.22;
		NORMAL=normalize(NORMAL+grain*vec3((finish.r-.5)*.72,(finish.g-.5)*.72,0.0));
	}
	ALBEDO = dyed;
	RIM = kind == 3 ? .045 : .12;
	RIM_TINT = .77;
	ROUGHNESS = kind == 3 ? .47+(finish.b-.5)*.06 : ((kind == 4 || kind == 5) ? finish.a : (kind == 2 ? .68 : .88)) - .025 * weave;
	METALLIC = kind == 3 ? .62 : .0;
	SPECULAR = kind == 3 ? .45 : .215;
}
