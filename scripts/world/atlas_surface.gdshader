shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying vec3 atlas_position;
varying vec4 atlas_color;

float atlas_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float atlas_noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(atlas_hash(i),atlas_hash(i+vec2(1.0,0.0)),f.x),
			mix(atlas_hash(i+vec2(0.0,1.0)),atlas_hash(i+vec2(1.0,1.0)),f.x),f.y);
}

float ink_line(float d, float thickness, float scale) {
	float smoothing=max(fwidth(d)*scale,0.007);
	return 1.0-smoothstep(thickness,thickness+smoothing,d);
}

void vertex() {
	atlas_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	atlas_color=COLOR;
}

void fragment() {
	vec3 base=atlas_color.rgb;
	vec2 p=atlas_position.xz;
	float grain=atlas_noise(p*29.0)-0.5;
	vec2 honey=abs(UV*2.0-1.0);
	float hex_border=.8660254-max(honey.x, honey.x*.5+honey.y*.8660254);
	float edges=ink_line(hex_border,0.020,0.72);
	if (atlas_color.a > 0.9) {
		float a=sin(dot(p,vec2(2.45,3.10))-TIME*.65);
		float b=sin(dot(p,vec2(-3.92,1.24))+TIME*.43);
		float foam=pow(max(0.0,(a+b)*.5),12.0);
		float ribbon=atlas_noise(p*2.7+vec2(TIME*.11,-TIME*.05));
		ALBEDO=base*(.87+.28*ribbon+.072*grain)+vec3(.11,.23,.22)*foam;
		ALBEDO=mix(ALBEDO,vec3(.055,.185,.195),edges*.28);
		NORMAL=normalize(NORMAL + vec3(a*.035,b*.020,(a-b)*.025));
		ROUGHNESS=.57;
		SPECULAR=.48;
	} else if (atlas_color.a < .23) {
		float weave=step(.51,fract((p.x+p.y)*6.5));
		ALBEDO=base*(.91+.045*weave+.06*grain);
		ALBEDO=mix(ALBEDO,vec3(.16,.19,.175),edges*.24);
		ROUGHNESS=1.0;
	} else {
		float coarse=atlas_noise(p*2.5);
		float w=fract(atlas_position.y*8.4 + (coarse-.5)*.24);
		float contours=ink_line(min(w,1.0-w),.023,.78);
		float major=step(.6,fract(atlas_position.y*1.67));
		ALBEDO=base*(.91+.18*coarse+.10*grain);
		ALBEDO=mix(ALBEDO,vec3(.21,.22,.115),edges*.32);
		ALBEDO=mix(ALBEDO,vec3(.32,.276,.142),contours*(.15+.12*major));
		ROUGHNESS=.97;
		SPECULAR=.22;
	}
}
