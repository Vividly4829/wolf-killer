shader_type spatial;
render_mode cull_disabled;

varying vec3 timber;
varying vec3 direction;

void vertex(){
	timber=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	direction = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment(){
	vec3 normal = abs(direction);
	vec2 p = normal.y>.68 ? timber.xz : vec2((normal.x>normal.z? timber.z: timber.x),timber.y);
	vec3 base = COLOR.rgb;
	float wood = step(.145,base.r);
	float siding = step(.62,base.r) * (1.-step(.5,normal.y));
	vec2 uv = mix(p,p.yx,step(.60,normal.y));
	float near_detail = 1.-smoothstep(.006,.035,length(fwidth(uv)));
	float knot = sin(uv.x*2.9+sin(uv.y*17.17))+sin(uv.x*3.16-uv.y*12.);
	float line = uv.y*297.+knot*1.98+sin(uv.x*2.46+uv.y*68.)*.7;
	float grain = sin(line)*.45+sin(line*.751)*.40+sin(line*2.65)*.15;
	float weather = sin(p.x*1.69+p.y*3.7)*sin(p.x*2.21-p.y*2.79);
	float plank=fract(timber.y*7.2);
	float seam=1.-smoothstep(.0,.055,plank);
	float lap=(1.-.22*seam*siding*near_detail);
	vec3 timber_color=base*(.815+.045*weather+.087*grain*near_detail)*lap;
	float fleck = sin(dot(p,vec2(335.,112.)))*cos(dot(p,vec2(196.,445.)));
	vec3 slate=base*(.87+.086*weather+.12*fleck*near_detail);
	vec3 painted = mix(slate,timber_color,wood);
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(painted,vec3(.001)),vec3(.53)) : painted;
	ROUGHNESS = mix(.51,.79,wood)+.06*grain*near_detail;
	SPECULAR = .33;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
