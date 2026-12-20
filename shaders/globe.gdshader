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
void fragment() {
	vec2 p = (UV-vec2(.704,.50))*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float grain = hash(vec3(floor(FRAGCOORD.xy),1.));
	float r = length(p);
	vec3 ink = vec3(.08,.22,.21);
	vec3 paper = vec3(.952,.908,.784) + .037*(grain-.5) - .08*length(UV-.5);
	vec2 grid = abs(fract((UV-.5)/SCREEN_PIXEL_SIZE/56.)-.5);
	vec3 c = paper - .037*step(min(grid.x,grid.y),.013);
	float theta = atan(p.y,p.x);
	c -= .28*(1.-smoothstep(.0004,.0016,min(abs(r-.404),abs(r-.442))));
	if (r>.409 && r<.409+.02*step(.986,cos(theta*72.))+.009*step(.975,cos(theta*360.))) c = ink;
	if (r < .385) {
		vec2 q = p/.385;
		vec3 n = vec3(q,sqrt(max(0.,1.-dot(q,q))));
		float a = TIME*.062;
		vec3 t = vec3(n.x*cos(a)-n.z*sin(a), n.y, n.x*sin(a)+n.z*cos(a));
		float h = noise(3.2*t)*.65+noise(t*9.)*.23+noise(24.*t)*.1+noise(70.*t)*.04;
		c = mix(vec3(.026,.24,.31),vec3(.21,.67,.67),smoothstep(.23,.52,h));
		if (h>.49) c = vec3(.72,.84,.69);
		if (h>.50) c = mix(vec3(.24,.54,.32),vec3(.83,.79,.43),smoothstep(.50,.73,h));
		if (h>.70 || abs(n.y)>.9) c = paper;
		float lat = abs(sin(12.*asin(n.y)));
		float lon = abs(sin(12.*atan(n.z,n.x)));
		c += .115*(1.-smoothstep(.0,.04,min(lat,lon)));
		c *= .58+.58*max(0.,dot(n,normalize(vec3(-.6,-.7,.8))));
		c += .05*grain;
		if (h>.513 && h<.56 && hash(floor(t*160.))>.925 && n.x>-.15) c += vec3(.87,.64,.24);
		c = mix(c,ink,smoothstep(.376,.385,r));
	}
	COLOR = vec4(c,1.);
}
