shader_type sky;
uniform float daylight = 0.0;
uniform bool blood_moon = false;
uniform float cloud_cover : hint_range(0.0,1.0) = .4;
uniform float aurora_strength : hint_range(0.0,1.0) = 0.0;
// Host-synchronized phase rather than TIME keeps online and split views aligned.
uniform float aurora_phase = 0.0;
uniform vec3 sun_direction = vec3(-.50,.40,-.77);
uniform float twilight = 0.0;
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
// Wind-stretched gouache strokes. Project onto the cloud deck so the
// same formations continue across the panoramic seam in both seats.
float cloud_density(vec3 d, float clock) {
    vec2 p=d.xz*vec2(2.85,3.3)+vec2(clock*.0028,clock*.0008);
    float h=d.y*(1.46-.48*d.y);
    float broad=cloud_brush(p+vec2(h*2.2,8.3*h));
    float cut=cloud_brush(p*1.82+vec2(11.2+14.*h,broad*.53-9.*h));
    float streak=cloud_brush(p*4.5+vec2(24.+h*37.,h*52.+cut*.52));
    return .49*broad+.31*cut+.20*streak+.47*cloud_cover-.091;
}
vec3 atmosphere(vec3 d,float mass) {
    float h=max(d.y,0.);
    float facing=max(dot(d,normalize(sun_direction)),0.);
    float rim=pow(facing,5.);
    vec3 horizon=mix(vec3(.748,.787,.718),vec3(1.,.412,.226),twilight);
    vec3 high=mix(vec3(.063,.294,.409),vec3(.151,.18,.34),twilight);
    vec3 air=mix(vec3(.371,.643,.70),vec3(.882,.462,.423),twilight);
    vec3 day=mix(mix(horizon,air,smoothstep(-.025,.235,h)),high,smoothstep(.10,.69,h));
    vec3 night=mix(vec3(.128,.231,.31),vec3(.015,.037,.103),smoothstep(-.035,.52,h));
    vec3 sky_color=mix(night,day,daylight);
    if(blood_moon) sky_color=mix(vec3(.36,.113,.101),vec3(.053,.025,.087),smoothstep(.0,.59,h));
    vec3 storm=mix(vec3(.075,.142,.21),vec3(.38,.495,.552),daylight);
    sky_color=mix(sky_color,storm,cloud_cover*cloud_cover*.74);
    // Broad flat banks, narrow sunlit edge, broken wisps below.
    float shade=smoothstep(.64,.67,mass)*.44+smoothstep(.77,.81,mass)*.56;
    vec3 shadow=mix(vec3(.266,.402,.505),vec3(.35,.197,.32),twilight);
    vec3 light=mix(vec3(.839,.817,.694),vec3(1.,.69,.421),twilight);
    vec3 clouds=mix(mix(vec3(.078,.137,.218),vec3(.029,.058,.136),shade),mix(light,shadow,shade),daylight);
    clouds=mix(clouds,storm*.9,cloud_cover*.53);
    float opacity=smoothstep(.559,.58,mass)*.84+smoothstep(.475,.56,mass)*.16;
    sky_color=mix(sky_color,clouds,opacity*smoothstep(.018,.122,h)*.88);
    sky_color+=vec3(.255,.131,.043)*rim*daylight*(1.-cloud_cover);
    sky_color+=vec3(.23,.084,.035)*twilight*(1.-smoothstep(.0,.31,h));
    if(aurora_strength>.001 && !blood_moon)
        sky_color+=northern_lights(d)*aurora_strength*(1.-opacity*.83)*.82;
    // Distant ridgelines sit behind all playable geometry and fade in storms.
    vec2 bearing=normalize(d.xz+vec2(.00001));
    if (h<.18) {
        float ridge=.012+.077*cloud_brush(bearing*6.2)+.032*cloud_brush(bearing*19.)+.009*cloud_brush(bearing*61.);
        vec3 distance_color=mix(vec3(.035,.087,.16),vec3(.294,.443,.53),daylight);
        distance_color=mix(distance_color,vec3(.369,.24,.32),twilight);
        float crest=1.-smoothstep(ridge-.002,ridge+.001,h);
        float snow=crest*smoothstep(.057,.079,ridge)*smoothstep(ridge-.02,ridge,h);
        sky_color=mix(sky_color,distance_color+snow*vec3(.26,.22,.17)*daylight,crest*.61*(1.-cloud_cover*.8));
        float near_ridge=.006+.053*cloud_brush(bearing*9.+17.)+.019*cloud_brush(bearing*36.);
        sky_color=mix(sky_color,distance_color*.75,(1.-smoothstep(near_ridge-.001,near_ridge+.002,h))*.67*(1.-cloud_cover*.72));
    }
    return sky_color;
}
void sky() {
	// A single pass also supports the shipped OpenGL compatibility renderer;
	// it avoids an extra screen buffer or a separate volumetric cloud pass.
	float clouds=cloud_density(EYEDIR,TIME);
	COLOR=atmosphere(EYEDIR,clouds);
		float clear=1.-smoothstep(.57,.81,clouds)*.96;
		float angle=dot(normalize(sun_direction),EYEDIR);
		float disk=smoothstep(.9986,.99886,angle);
		float halo=pow(max(angle,0.0),180.0);
		if(daylight>.12) {
			COLOR+=vec3(.24,.19,.12)*halo*clear*daylight;
			COLOR=mix(COLOR,vec3(1.0,.91,.72),disk*clear*daylight);
		} else {
			float moon=smoothstep(.9977,.998,angle);
			if(!blood_moon) {
				float shadow=smoothstep(.9977,.998,dot(normalize(sun_direction+vec3(.033,.011,0)),EYEDIR));
				moon*=1.0-shadow;
			}
			COLOR+=vec3(.115,.184,.215)*halo*clear;
			COLOR=mix(COLOR,blood_moon ? vec3(.74,.24,.12) : vec3(.94,.92,.74),moon*clear);
			vec2 star_uv=vec2(atan(EYEDIR.x,-EYEDIR.z),asin(clamp(EYEDIR.y,-1.0,1.0)))*vec2(125.0,115.0);
			vec2 cell=floor(star_uv);
			float star=fract(sin(dot(cell,vec2(127.1,311.7)))*43758.5453);
			float pin=1.0-smoothstep(.02,.14,length(fract(star_uv)-vec2(.5)));
			COLOR+=vec3(.38,.46,.58)*pin*step(.992,star)*smoothstep(.08,.30,EYEDIR.y)*clear;
		}
}
