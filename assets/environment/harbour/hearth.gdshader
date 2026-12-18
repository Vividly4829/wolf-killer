shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool vapour=false;
float grain(vec2 p){
	vec3 v=fract(vec3(p.xyx)*.1031);
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float curl(vec2 p){
	vec2 q=floor(p), w=fract(p);
	w=w*w*(3.-2.*w);
	return mix(mix(grain(q),grain(q+vec2(1.,0.)),w.x),mix(grain(q+vec2(0.,1.)),grain(q+vec2(1.)),w.x),w.y);
}
void vertex(){
	if(vapour){
		float size=length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*size,INV_VIEW_MATRIX[1]*size,INV_VIEW_MATRIX[2]*size,MODEL_MATRIX[3]);
	}
}
void fragment(){
	vec2 p=vec2(UV.x,1.-UV.y);
	vec2 flow=p*vec2(3.1,1.77)-vec2(.056,.97)*TIME;
	float billow=curl(flow);
	float n=.51*billow+.32*curl(flow*2.7+billow-.7*TIME)+.17*curl(flow*7.3);
	if(vapour){
		ALBEDO=vec3(.84,.83,.81);
		ALPHA=.27*(1.-smoothstep(.04,.89,dot(UV*2.-1.,UV*2.-1.)+.39*(n-.5)))*smoothstep(.23,.8,n);
	}else{
		float x=abs(p.x-.48+.34*(n-.5)*p.y);
		float fuel=1.02-1.38*p.y-.73*x-.29*pow(2.*x,3.)+1.43*(n-.5);
		vec3 heat=mix(vec3(.019,.013,.012),vec3(.57,.071,.009),smoothstep(-.27,.13,fuel));
		heat=mix(heat,vec3(1.,.46,.046),smoothstep(.014,.27,fuel));
		heat=mix(heat,vec3(1.,.91,.55),smoothstep(.26,.71,fuel));
		ALBEDO=heat*(.87+.83*n)*smoothstep(.006,.14,p.y);
		ALPHA=1.;
	}
}
