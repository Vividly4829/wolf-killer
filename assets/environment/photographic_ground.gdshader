shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform bool terrain=true;
uniform bool photo_architecture=false;
uniform int season=2;
uniform vec2 cabin_outline[10];
uniform sampler2D grass_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_roughness : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D forest_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D forest_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D forest_roughness : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D snow_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D snow_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D snow_roughness : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 world_position;
varying vec3 world_normal;
float noise(vec2 p) {
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 vec4 h=fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1,0),vec2(127.1,311.7)),dot(i+vec2(0,1),vec2(127.1,311.7)),dot(i+vec2(1),vec2(127.1,311.7))))*43758.5453);
 return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
bool indoors(vec2 p) {
 bool inside=false; int j=9;
 for(int i=0;i<10;i++) {
  vec2 a=cabin_outline[i], b=cabin_outline[j];
  if((a.y>p.y)!=(b.y>p.y)) { if(p.x<(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x) inside=!inside; }
  j=i;
 }
 return inside;
}
vec3 normal_sample(sampler2D tex,vec2 uv) {
 vec2 xy=texture(tex,uv).rg*2.0-1.0;
 return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));
}
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;
 world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
 vec3 p=world_position, n=normalize(world_normal);
 vec3 weights=pow(abs(n),vec3(4)); weights/=max(.001,weights.x+weights.y+weights.z);
 vec3 rock=texture(rock_albedo,p.zy*.55).rgb*weights.x+texture(rock_albedo,p.xz*.55).rgb*weights.y+texture(rock_albedo,p.xy*.55).rgb*weights.z;
 float grey=dot(rock,vec3(.3,.59,.11)); rock=mix(vec3(grey)*vec3(.94,1.02,1.06),rock,.28);
 vec2 uv=p.xz*.38;
 float litter=smoothstep(.36,.72,noise(p.xz*.10+vec2(71,19)));
 vec3 meadow=mix(texture(grass_albedo,uv).rgb,texture(forest_albedo,p.xz*.31).rgb,litter*.56);
 if(season==2) meadow*=vec3(.89,.88,.72);
 float green=smoothstep(.98,1.13,COLOR.g/max(.001,COLOR.r))*smoothstep(1.05,1.28,COLOR.g/max(.001,COLOR.b));
 float slope=smoothstep(.48,.84,n.y);
 float meadow_weight=green*slope;
 float macro=.83+.20*noise(p.xz*.035)+.07*noise(p.xz*.23);
 // Broken fields of pigment anchor the texture to the slope. Leave the
 // scanned grain in the foreground and lose it progressively in the mist.
 vec2 stroke=mat2(vec2(.85,.52),vec2(-.52,.85))*p.xz;
 float dab=noise(stroke*vec2(.34,1.12)+litter*.7);
 float wash=noise(stroke*vec2(.13,.29)+dab*.31);
 float tone=.54*smoothstep(.29,.34,wash)+.28*smoothstep(.58,.64,wash)+.18*dab;
 vec3 slate=mix(vec3(.079,.133,.18),vec3(.258,.312,.348),tone);
 vec3 heath=mix(vec3(.047,.126,.099),vec3(.252,.34,.129),tone);
 if(season==2) heath=mix(vec3(.119,.097,.079),vec3(.447,.234,.077),tone);
 float detail=1.-smoothstep(6.,34.,length(VERTEX));
 vec3 result=mix(mix(slate,rock*.4,.22*detail),mix(heath,meadow*.66,.24*detail),meadow_weight)*macro;
 vec2 rock_uv=p.xz*.55; vec3 tangent=vec3(1,0,0), bitangent=vec3(0,0,1);
 if(abs(n.x)>abs(n.y) && abs(n.x)>abs(n.z)) {rock_uv=p.zy*.55;tangent=vec3(0,0,1);bitangent=vec3(0,1,0);}
 else if(abs(n.z)>abs(n.y)) {rock_uv=p.xy*.55;tangent=vec3(1,0,0);bitangent=vec3(0,1,0);}
 vec3 rock_n=normal_sample(rock_normal,rock_uv);
 vec3 grass_n=mix(normal_sample(grass_normal,uv),normal_sample(forest_normal,p.xz*.31),litter*.56);
 vec3 bumped=mix(normalize(n*rock_n.z+tangent*rock_n.x*.65+bitangent*rock_n.y*.65),normalize(n*grass_n.z+vec3(grass_n.x,0,grass_n.y)*.58),meadow_weight);
 float rough=mix(texture(rock_roughness,rock_uv).r,mix(texture(grass_roughness,uv).r,texture(forest_roughness,p.xz*.31).r,litter*.56),meadow_weight);
 bool sheltered=indoors(p.xz) && p.y<6.35;
 if(season==3 && !sheltered) {
  float snow=smoothstep(.36+noise(p.xz*.42)*.14,.79,n.y);
  vec3 snow_c=texture(snow_albedo,p.xz*.48).rgb;
  snow_c=mix(vec3(.31,.465,.68),vec3(.63,.733,.824),dot(snow_c,vec3(.3,.59,.11)));
  vec3 snow_n=normal_sample(snow_normal,p.xz*.48);
  vec3 drifts=mix(vec3(.287,.433,.65),vec3(.674,.768,.845),.19+.69*tone);
  result=mix(result,mix(drifts,snow_c,.18+.11*detail)*macro,snow);
  bumped=normalize(mix(bumped,normalize(n*snow_n.z+vec3(snow_n.x,0,snow_n.y)*.42),snow));
  rough=mix(rough,max(.72,texture(snow_roughness,p.xz*.48).r),snow);
 }
 // The neighboring roof batch also contains rock. Its authored alpha marks
 // architecture so photographic stone is never painted over roof panels.
 if(photo_architecture && COLOR.a<.9) {result=COLOR.rgb;bumped=n;rough=.83;}
 if(sheltered) {result=COLOR.rgb*.65;bumped=n;}
 bumped=normalize(mix(n,bumped,.38*detail));
 NORMAL=normalize((VIEW_MATRIX*vec4(bumped,0)).xyz);
 ALBEDO=result; ROUGHNESS=clamp(rough,.46,.98); SPECULAR=.12;
}
