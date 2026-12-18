shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform int season=2;
uniform bool low_brush=false;
uniform bool terrain=false;
uniform bool photo_architecture=true;
uniform sampler2D bark_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D needles_albedo : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D broadleaf_albedo : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D needles_normal : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D broadleaf_normal : hint_normal,filter_linear_mipmap_anisotropic;
varying vec3 world_position;
varying vec3 normal_world;
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;
 normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
 bool wood=COLOR.a<.65;
 bool evergreen=COLOR.a>.65 && COLOR.a<.90;
 vec3 albedo=COLOR.rgb;
 if(wood) {
  vec2 uv=vec2(world_position.x+world_position.z,world_position.y)*vec2(2.0,.65);
  albedo=texture(bark_albedo,uv).rgb*.76;
  vec2 grain=texture(bark_normal,uv).rg*2.0-1.0;
  vec3 n=normalize(normal_world+vec3(grain.x,grain.y*.4,-grain.x)*.18);
  NORMAL=normalize((VIEW_MATRIX*vec4(n,0)).xyz);
 } else {
  vec4 photographed=evergreen ? texture(needles_albedo,UV) : texture(broadleaf_albedo,UV);
  if(low_brush) {
   // Cut a tapered spray with paired leaves from each shrub card.
   float t=UV.y;
   float width=.088+(.98-.59*t)*(.26+.69*abs(sin(t*12.57+step(.5,UV.x)*.73)));
   if(abs(UV.x*2.-1.)>width*(1.-smoothstep(.81,1.,t))) discard;
  } else if(photographed.a<.40) discard;
  float pigment=dot(photographed.rgb,vec3(.25,.59,.16));
  float patch=.5+.5*sin(dot(floor(world_position*vec3(.74,1.87,.78)),vec3(1.41,2.46,.84)));
  float paint=.28*patch+.45*smoothstep(.17,.25,pigment)+.27*smoothstep(.39,.46,pigment);
  albedo=mix(vec3(.027,.085,.091),vec3(.111,.264,.212),paint);
  if(!evergreen) albedo=mix(vec3(.072,.147,.084),vec3(.317,.415,.153),paint);
  albedo=mix(albedo,photographed.rgb,.115);
  NORMAL_MAP=evergreen ? texture(needles_normal,UV).rgb : texture(broadleaf_normal,UV).rgb;
  NORMAL_MAP_DEPTH=.13;
  float leaf_grain=.90+.10*sin(world_position.x*47.0+world_position.y*31.0+world_position.z*37.0);
  if(season==2 && !evergreen) albedo=mix(vec3(.226,.063,.029),vec3(.84,.392,.073),paint);
  if(season==3 && !evergreen && !low_brush) discard;
  if(season==2 && low_brush) albedo=mix(vec3(.177,.054,.049),vec3(.59,.216,.056),.28*paint+.72*UV.y);
  if(season==3 && low_brush) albedo=mix(vec3(.052,.094,.112),vec3(.174,.24,.246),paint);
  albedo*=mix(1.,leaf_grain,.37);
  BACKLIGHT=albedo*.35;
 }
 if(season==3) {
  float cap=smoothstep(.46,.83,normal_world.y);
  albedo=mix(albedo,vec3(.62,.69,.73),cap*.88);
 }
 if(!FRONT_FACING) NORMAL=-NORMAL;
 ALBEDO=albedo; ROUGHNESS=.91; SPECULAR=.18;
}
