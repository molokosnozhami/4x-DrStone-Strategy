shader_type spatial;
render_mode unshaded;
uniform int kind = 0;
varying vec3 world_pos;
varying vec3 normal_world;
void vertex() {
	world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if (kind==2) VERTEX.x += .048*sin(TIME*1.6+world_pos.x+world_pos.z)*max(VERTEX.y,0.);
}
void fragment() {
	vec2 p = world_pos.xz;
	float grain = fract(sin(dot(floor(p*85.),vec2(12.9898,78.233)))*43758.5453);
	float d = dot(normal_world,normalize(vec3(-.6,.9,.28)));
	float shade = .61+.22*step(.0,d)+.17*step(.57,d);
	vec3 base = COLOR.rgb;
	if (kind==1) {
		float wave = sin(17.*p.y+sin(5.*p.x+TIME*.8)+TIME*1.3);
		base += .21*step(.94,wave)*step(.5,sin(p.x*3.+p.y*2.+TIME*.6));
	}
	if (kind==3) {
		base -= .045*step(.96,fract((p.x+p.y*.41)*8.));
	} else {
		base *= 1.-.13*step(.80,sin(p.y*.38+TIME*.15)*cos(.55*p.x+TIME*.08));
		if (d<.22) base *= 1.-.15*step(.8,fract((world_pos.x+world_pos.y*.5)*19.));
	}
	ALBEDO = base*shade + (grain-.5)*.032;
}
