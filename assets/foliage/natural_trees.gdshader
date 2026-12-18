shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform int season=2;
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
  if(photographed.a<.40) discard;
  albedo=photographed.rgb*.82;
  NORMAL_MAP=evergreen ? texture(needles_normal,UV).rgb : texture(broadleaf_normal,UV).rgb;
  NORMAL_MAP_DEPTH=.35;
  float leaf_grain=.90+.10*sin(world_position.x*47.0+world_position.y*31.0+world_position.z*37.0);
  if(season==2 && !evergreen) albedo=mix(albedo,vec3(.39,.22,.055),.76);
  if(season==3 && !evergreen) discard;
  albedo*=leaf_grain;
  BACKLIGHT=albedo*.35;
 }
 if(season==3) {
  float cap=smoothstep(.46,.83,normal_world.y);
  albedo=mix(albedo,vec3(.62,.69,.73),cap*.88);
 }
 if(!FRONT_FACING) NORMAL=-NORMAL;
 ALBEDO=albedo; ROUGHNESS=.91; SPECULAR=.18;
}
