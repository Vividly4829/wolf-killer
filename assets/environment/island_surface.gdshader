shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform bool terrain = false;
uniform bool photo_architecture = false;
uniform int season = 2;
uniform vec2 cabin_outline[10];
varying vec3 world_position;
varying vec3 world_normal;

float brush(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(cell + vec2(1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

bool indoors(vec2 p) {
	bool inside = false;
	int j = 9;
	for (int i = 0; i < 10; i++) {
		vec2 a = cabin_outline[i];
		vec2 b = cabin_outline[j];
		if ((a.y > p.y) != (b.y > p.y)) {
			if (p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) inside = !inside;
		}
		j = i;
	}
	return inside;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base=COLOR.rgb;
	vec3 n=normalize(world_normal);
	vec2 uv=world_position.xz;
	if(abs(n.x)>abs(n.y) && abs(n.x)>abs(n.z)) uv=world_position.zy;
	else if(abs(n.z)>abs(n.y)) uv=world_position.xy;
	float wash=brush(uv*.65);
	float fine=brush(uv*5.2+vec2(31.7,-14.8));
	float grain=.82+.09*smoothstep(.26,.31,wash)+.09*smoothstep(.58,.63,wash)+fine*.039;
	bool grass=base.g>base.r*1.06 && base.g>base.b*1.22;
	bool red_paint=base.r>base.g*1.65 && base.r>base.b*1.75;
	bool timber=base.r>base.b*1.38 && base.g>base.b*1.1 && !grass;
	bool pale=base.r>.63 && base.g>.57 && base.b>.45;
	bool sheltered=indoors(world_position.xz) && world_position.y<6.35;
	vec3 result;
	if(terrain && grass) {
		float meadow=brush(world_position.xz*.27);
		result=mix(vec3(.16,.19,.075),vec3(.29,.255,.125),meadow);
		float litter=smoothstep(.55,.75,brush(world_position.xz*.62+vec2(12,-4)));
		result=mix(result,vec3(.30,.155,.065),litter*.42)*grain;
	} else if(terrain) {
		float earth=smoothstep(.035,.15,base.r-base.b);
		result=mix(vec3(.17,.195,.205),vec3(.26,.215,.155),earth)*(.82+wash*.23+fine*.08);
	} else if(red_paint) result=vec3(.419,.089,.049)*grain;
	else if(pale) result=vec3(.635,.627,.531)*grain;
	else if(timber) result=vec3(.329,.173,.081)*(.78+min(base.r*1.6,.5))*grain;
	else if(grass) result=mix(vec3(.13,.18,.065),vec3(.30,.215,.09),wash)*grain;
	else {
		float value=dot(base,vec3(.25,.5,.25));
		result=mix(vec3(.06,.085,.10),vec3(.27,.32,.35),clamp(value*1.8,0,1))*grain;
	}
	if(sheltered && (timber || red_paint)) result=vec3(.32,.20,.105)*grain;
	if(photo_architecture && COLOR.a<.9) result=base*grain;
	if(grass && season<2 && !(photo_architecture && COLOR.a<.9)) result=mix(vec3(.08,.15,.04),vec3(.20,.27,.09),wash)*grain;
	float snow=0.0;
	if(season==3 && !sheltered) {
		float drift=brush(world_position.xz*.44+vec2(23.1,7.4));
		snow=smoothstep(.28+drift*.12,.78,n.y)*.96;
		vec3 snow_color=mix(vec3(.297,.443,.613),vec3(.674,.761,.839),wash*.58+fine*.42);
		result=mix(result,snow_color,snow);
	}
	// Small surface variation affects light, without displacing collision/mesh
	// vertices. Fade out at distance so fine detail cannot shimmer in motion.
	float detail=(1.0-smoothstep(10.0,42.0,length(VERTEX)))*(terrain ? .045 : .012);
	vec3 ripple=vec3(sin(world_position.x*17.0+fine*3.0),0,cos(world_position.z*19.0+fine*2.0));
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+ripple*detail),0)).xyz);
	ALBEDO=result;
	ROUGHNESS=mix(terrain ? .94 : (pale ? .82 : .88),.88,snow);
	SPECULAR=.11;
	EMISSION=sheltered ? vec3(.012,.006,.002) : vec3(0.0);
}
