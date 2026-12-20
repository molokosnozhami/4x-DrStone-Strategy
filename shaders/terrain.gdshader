shader_type spatial;
render_mode unshaded;
#include "res://shaders/type.gdshaderinc"
uniform float density=1.0;
uniform float motion=1.0;
varying flat int kind;
uniform float zoom=15.;
varying vec3 world;
varying vec3 norm;
void vertex(){
	kind=int(INSTANCE_CUSTOM.x*3.+.5);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	norm=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec2 p=world.xz;
	vec2 eye=(VIEW_MATRIX*vec4(world,1.)).xy*vec2(1.,-1.);
	float t=TIME*motion;
	vec2 uv=eye*vec2(11.,7.)*density*clamp(16./zoom,.27,1.52);
	vec2 cell=floor(uv);
	float h=fract(sin(dot(cell,vec2(34.15,61.732)))*4192.3);
	float wind=sin(p.x*3.+t*1.6+p.y*1.2);
	float sun=.81+.16*sin(.59*p.x+.32*p.y+t*.15);
	float side=step(.51,norm.y);
	vec3 base=COLOR.rgb;
	int mark=h<.52?0:(h<.75?11:7);
	float strength=mix(.16,.85,h);
	vec2 st=fract(uv);
	if(kind==1){
		float wave=sin(cell.y+cell.x*.24+t*1.4);
		mark=wave>.21?1:2;
		strength=.16+.72*smoothstep(.15,.95,wave);
		st.y+=.10*sin(t+cell.x*.25);
		base=mix(base,vec3(.09,.77,.94),.25+.24*sin(.91*p.x+.87*p.y+t*.5));
	}else if(kind==3){
		mark=h>.985?6:0;
		strength=h>.985?.55:.15;
	}else if(base.r>base.g){
		mark=h>.86?1:(h>.66?2:0);
	}else{
		if(h>.83) mark=wind>.0?3:4;
		st.x+=wind*.11*(1.-st.y);
	}
	float ink=glyph(st,mark)*strength;
	vec3 color=base*(.32+.25*side)*sun + base*ink*.94;
	if(kind==3) color=vec3(.023,.055,.091)+vec3(.09,.24,.31)*ink;
	if(!OUTPUT_IS_SRGB) color=pow(max(color,vec3(0.)),vec3(2.2));
	ALBEDO=color;
}
