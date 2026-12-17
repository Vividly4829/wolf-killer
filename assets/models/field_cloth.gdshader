shader_type spatial;
render_mode cull_back;

uniform vec3 coat : source_color;
uniform vec3 complexion : source_color;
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
	if (kind == 1) {
		vec2 textile = vec2(local_point.x+.7*local_point.z,local_point.y);
		float relief = 1.0 - smoothstep(.01,.035,length(fwidth(textile)));
		float crease = sin(94.0*textile.y + 2.47*sin(17.5*textile.x+8.1*textile.y));
		float patina = sin(51.1*textile.x+41.0*textile.y)*sin(43.0*textile.y-24.1*textile.x);
		dyed *= coat * 1.07;
		dyed *= 1.0 + weave*.09 + relief*(crease*.045 + patina*.05);
		NORMAL = normalize(NORMAL + relief*vec3(.02*patina,.055*crease,0.0));
	} else if (kind == 2) {
		dyed *= complexion;
	} else if (kind == 4) {
		dyed *= 1.0 + weave * .055;
	}
	ALBEDO = dyed;
	ROUGHNESS = kind == 3 ? .34 : (kind == 4 ? .56 : .82) - .08 * weave;
	METALLIC = kind == 3 ? .68 : .0;
	SPECULAR = kind == 2 ? .32 : .45;
}
