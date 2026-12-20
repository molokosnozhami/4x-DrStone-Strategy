shader_type canvas_item;

float hash(vec3 p) {
	p = fract(p*.1031);
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 u = smoothstep(vec3(0.), vec3(1.),fract(p));
	vec2 k = vec2(0.,1.);
	return mix(mix(mix(hash(i),hash(i+k.yxx),u.x),mix(hash(i+k.xyx),hash(i+k.yyx),u.x),u.y),
		mix(mix(hash(i+k.xxy),hash(i+k.yxy),u.x),mix(hash(i+k.xyy),hash(i+k.yyy),u.x),u.y),u.z);
}
#include "res://shaders/type.gdshaderinc"
uniform float motion=1.;
void fragment() {
	float t=TIME*motion;
	vec2 p=(UV-vec2(.699,.49))*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float r=length(p);
	float star=hash(vec3(floor(FRAGCOORD.xy*.65),1.));
	vec3 c=vec3(.017,.036,.076)+vec3(.04,.11,.14)*(1.-smoothstep(.20,.78,r));
	c+=vec3(.055,.32,.35)*exp(-abs(.368-r)*23.);
	c+=.48*step(.998,star)*(.63+.37*sin(t+star*98.));
	float angle=atan(p.y,p.x);
	c+=vec3(.15,.55,.54)*(1.-smoothstep(.0001,.0013,min(abs(r-.404),abs(r-.446))))*.63;
	if(r>.412 && r<.414+.018*step(.99,cos(angle*48.))+.006*step(.98,cos(angle*240.))) c+=vec3(.29,.64,.65);
	if(r<.375){
		vec2 uv=p*vec2(162.,110.);
		vec2 q=(floor(uv)+.5)/vec2(162.,110.)/.375;
		vec3 n=vec3(q,sqrt(max(0.,1.-dot(q,q))));
		float a=t*.075+.87;
		vec3 v=vec3(n.x*cos(a)-n.z*sin(a),n.y,n.x*sin(a)+n.z*cos(a));
		float h=noise(v*3.2)*.63+noise(v*9.)*.27+noise(v*23.)*.10;
		float sky=noise(v*5.2+vec3(t*.13,0.,0.))*.8+noise(v*15.)*.2;
		float light=.42+.66*max(0.,dot(n,normalize(vec3(-.6,-.65,.9))));
		int mark=h<.43?0:(h<.5?1:(h<.55?6:(h<.62?5:10)));
		vec3 palette=mix(vec3(.08,.47,.86),vec3(.11,.93,.87),smoothstep(.22,.51,h));
		if(h>.50) palette=mix(vec3(.32,1.,.72),vec3(.98,.89,.53),smoothstep(.51,.76,h));
		if(h>.5 && h<.62 && hash(floor(v*100.))>.975-.09*smoothstep(0.,12.,t)){palette=vec3(1.,.63,.18); mark=8;light=1.6;}
		if(sky>.66 || abs(n.y)>.9){palette=vec3(.87,.99,1.);mark=sky>.75?5:9;}
		c=palette*(.136+.96*glyph(fract(uv),mark))*light;
		c+=vec3(.27,.75,.91)*pow(r/.375,23.)*.63;
	}
	COLOR=vec4(c,1.);
}
