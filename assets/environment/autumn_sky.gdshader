shader_type sky;
render_mode use_half_res_pass;
uniform float daylight = 0.0;
uniform bool blood_moon = false;
uniform float cloud_cover : hint_range(0.0,1.0) = .4;
uniform float aurora_strength : hint_range(0.0,1.0) = 0.0;
// Host-synchronized phase rather than TIME keeps online and split views aligned.
uniform float aurora_phase = 0.0;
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
void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 horizon = vec3(.51, .46, .51);
	vec3 zenith = vec3(.18, .205, .30);
	vec3 autumn = mix(horizon, zenith, smoothstep(0.0, .85, height));
	autumn = mix(autumn,mix(vec3(.74,.81,.84),vec3(.20,.43,.65),height),daylight);
	float aurora = aurora_strength * (1.0 - smoothstep(.0, .12, daylight));
	if(blood_moon) aurora = 0.0;
	autumn = mix(autumn, mix(vec3(.055,.105,.15), vec3(.012,.025,.065), height), aurora);
	if(blood_moon) autumn = mix(vec3(.39,.095,.09),vec3(.075,.035,.08),height);
	vec2 uv = EYEDIR.xz / max(.15, EYEDIR.y + .24) + vec2(TIME * .002, TIME * .0008);
	float wash = cloud_brush(uv * .68);
	float broad = floor(wash * 5.0) / 5.0;
	float clouds = smoothstep(.65 - cloud_cover * .5, .95 - cloud_cover * .5, broad);
	vec3 cloud_color = mix(vec3(.10,.12,.17),vec3(.62,.66,.69),daylight);
	autumn = mix(autumn, cloud_color, clouds * mix(.25,.85,cloud_cover));
	float moon_angle = dot(normalize(vec3(-.50, .40, -.77)), EYEDIR);
	float moon_halo = pow(max(moon_angle, 0.0), 90.0);
	float moon_disk = smoothstep(.9964, .9970, moon_angle) * (1.0 - clouds * cloud_cover * .75);
	if(!blood_moon && daylight < .1) {
		float shadow = smoothstep(.9965,.9970,dot(normalize(vec3(-.468,.410,-.77)),EYEDIR));
		moon_disk *= 1.0-shadow;
	}
	COLOR = mix(autumn + vec3(.14, .13, .18) * moon_halo, vec3(.93, .91, .80), moon_disk);
	if(aurora > .001) {
		vec2 star_uv = vec2(atan(EYEDIR.x, -EYEDIR.z), asin(clamp(EYEDIR.y,-1.0,1.0))) * vec2(100.0,95.0);
		vec2 cell = floor(star_uv);
		float star = fract(sin(dot(cell,vec2(127.1,311.7))) * 43758.5453);
		float pin = 1.0 - smoothstep(.025,.16,length(fract(star_uv)-vec2(.5)));
		COLOR += vec3(.52,.65,.82) * pin * step(.988,star) * smoothstep(.08,.30,EYEDIR.y) * aurora;
		COLOR += northern_lights(EYEDIR) * aurora * (1.0-clouds*cloud_cover);
	}
	if(blood_moon) COLOR = mix(COLOR,vec3(1.0,.48,.29),moon_disk);
}
