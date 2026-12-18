shader_type sky;
uniform float daylight = 0.0;
uniform bool blood_moon = false;
uniform float cloud_cover : hint_range(0.0,1.0) = .4;
uniform float aurora_strength : hint_range(0.0,1.0) = 0.0;
// Host-synchronized phase rather than TIME keeps online and split views aligned.
uniform float aurora_phase = 0.0;
uniform vec3 sun_direction = vec3(-.50,.40,-.77);
uniform sampler2D photographed_sky : source_color,filter_linear_mipmap,repeat_enable;
float cloud_brush(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(cell + vec2(1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
vec3 northern_lights(vec3 direction) {
	float heading = atan(direction.x, -direction.z);
	float elevation = asin(clamp(direction.y, -1.0, 1.0));
	float northern_sky = smoothstep(-.15, .55, -direction.z) * smoothstep(.06, .20, elevation);
	vec3 glow = vec3(0.0);
	for(int layer = 0; layer < 3; layer++) {
		float index = float(layer);
		float folds = cloud_brush(vec2(heading * 4.0 + index * 19.0, sin(aurora_phase + index) * .8));
		float base = .24 + index * .17 + sin(heading * 2.8 + aurora_phase + index) * .09;
		base += sin(heading * 8.0 - aurora_phase * 2.0 + index * 2.0) * .025 + folds * .07;
		float rise = elevation - base;
		float curtain = smoothstep(-.012, .025, rise) * exp(-max(rise, 0.0) * (8.0 + index));
		curtain *= 1.0 - smoothstep(.26, .48, rise);
		float fine = cloud_brush(vec2(heading * 115.0 + folds * 3.0, index * 37.0 + sin(aurora_phase) * .7));
		float rays = .22 + .78 * pow(fine, 1.4);
		float flowing = .35 + .65 * cloud_brush(vec2(heading * 11.0 + index * 13.0, cos(aurora_phase * 2.0 + index) * 1.3));
		vec3 tint = mix(vec3(.12, 1.0, .45), vec3(.50, .20, .92), smoothstep(.10, .32, rise));
		glow += tint * curtain * rays * flowing * (.82 - index * .17);
	}
	return glow * northern_sky;
}
// Continuous cloud density: broad volumes, smaller wisps and soft edges.
float cloud_density(vec3 direction, float clock) {
	vec2 uv = direction.xz / max(.16, direction.y + .20);
	uv += vec2(clock * .0014, clock * .0007);
	float broad = cloud_brush(uv * .58);
	float detail = cloud_brush(uv * 1.53 + vec2(17.3,-8.2));
	float wisps = cloud_brush(uv * 4.10 + vec2(-11.4,21.8));
	float mass = broad * .57 + detail * .29 + wisps * .14;
	return smoothstep(.66 - cloud_cover * .47, .87 - cloud_cover * .43, mass);
}
vec3 atmosphere(vec3 direction, float clouds) {
	float height = max(direction.y,0.0);
	float gradient = pow(height,.52);
	vec3 day = mix(vec3(.37,.49,.59),vec3(.055,.19,.36),gradient);
	vec3 night = mix(vec3(.042,.058,.087),vec3(.009,.019,.043),gradient);
	vec3 sky_color = mix(night,day,daylight);
	vec2 panorama_uv=vec2(atan(direction.x,-direction.z)/6.2831853+.5,acos(clamp(direction.y,-1.0,1.0))/3.14159265);
	vec3 photograph=texture(photographed_sky,panorama_uv).rgb;
	photograph=photograph/(vec3(1.0)+photograph);
	sky_color=mix(sky_color,photograph,daylight*(.87-cloud_cover*.38));
	float sun_facing = max(dot(direction,normalize(sun_direction)),0.0);
	float haze = pow(sun_facing,8.0) * pow(1.0-height,2.0) * daylight;
	sky_color += vec3(.12,.095,.056) * haze * (1.0-cloud_cover*.65);
	if(blood_moon) sky_color = mix(vec3(.14,.046,.046),vec3(.026,.017,.038),gradient);
	float lit_edge = .08*(1.0-clouds);
	vec3 cloud_shade = mix(vec3(.028,.038,.057),vec3(.27,.32,.38),daylight);
	vec3 cloud_light = mix(vec3(.064,.079,.105),vec3(.57,.61,.64),daylight);
	vec3 cloud_color = mix(cloud_light,cloud_shade,smoothstep(.08,.85,clouds));
	cloud_color += vec3(.18,.16,.12) * max(lit_edge,0.0) * daylight;
	sky_color = mix(sky_color,cloud_color,clouds * mix(.55,.97,cloud_cover));
	float aurora = aurora_strength * (1.0-smoothstep(0.0,.12,daylight));
	if(aurora>.001 && !blood_moon) sky_color += northern_lights(direction)*aurora*(1.0-clouds*.90)*.68;
	return sky_color;
}
void sky() {
	// A single pass also supports the shipped OpenGL compatibility renderer;
	// it avoids an extra screen buffer or a separate volumetric cloud pass.
	float clouds=cloud_density(EYEDIR,TIME);
	COLOR=atmosphere(EYEDIR,clouds);
		float clear=1.0-clouds*.94;
		float angle=dot(normalize(sun_direction),EYEDIR);
		float disk=smoothstep(.99994,.99997,angle);
		float halo=pow(max(angle,0.0),180.0);
		if(daylight>.12) {
			COLOR+=vec3(.24,.19,.12)*halo*clear*daylight;
			COLOR=mix(COLOR,vec3(1.0,.91,.72),disk*clear*daylight);
		} else {
			float moon=smoothstep(.99968,.99978,angle);
			if(!blood_moon) {
				float shadow=smoothstep(.99969,.99979,dot(normalize(sun_direction+vec3(.013,.004,0)),EYEDIR));
				moon*=1.0-shadow;
			}
			COLOR+=vec3(.035,.050,.080)*halo*clear;
			COLOR=mix(COLOR,blood_moon ? vec3(.74,.24,.12) : vec3(.72,.76,.74),moon*clear);
			vec2 star_uv=vec2(atan(EYEDIR.x,-EYEDIR.z),asin(clamp(EYEDIR.y,-1.0,1.0)))*vec2(125.0,115.0);
			vec2 cell=floor(star_uv);
			float star=fract(sin(dot(cell,vec2(127.1,311.7)))*43758.5453);
			float pin=1.0-smoothstep(.02,.14,length(fract(star_uv)-vec2(.5)));
			COLOR+=vec3(.38,.46,.58)*pin*step(.992,star)*smoothstep(.08,.30,EYEDIR.y)*clear;
		}
}
