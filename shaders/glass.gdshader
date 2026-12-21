shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 extent;
uniform vec2 cursor=vec2(-300.);
uniform vec4 dye : source_color;
uniform float blur=2.;
uniform float strength=.85;
uniform float motion=1.;
varying vec2 point;
void vertex(){point=VERTEX;}
void fragment(){
	vec2 half_size=extent*.5;
	float radius=min(20.,min(half_size.x,half_size.y)*.68);
	vec2 d=abs(point-half_size)-half_size+radius;
	float sdf=length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-radius;
	float rim=1.-smoothstep(.2,1.7,abs(sdf+.6));
	float sheen=exp(-abs(sdf)*.28);
	vec2 uv=point/max(extent,vec2(1.));
	vec2 dir=normalize(point-half_size+vec2(.0001));
	vec3 bg=textureLod(scene,SCREEN_UV-dir*SCREEN_PIXEL_SIZE*sheen*5.,blur).rgb;
	vec3 col=mix(bg,dye.rgb,strength);
	float glint=.5+.5*cos(uv.x*4.+uv.y*2.+TIME*.49*motion);
	float hover=1.-smoothstep(0.,148.,length(cursor-point));
	col+=vec3(.11,.23,.27)*(.23*(1.-uv.y)+hover*.34+sheen*.24);
	col+=vec3(.33,.69,.76)*rim*(.28+glint*.48+hover*.18);
	COLOR=vec4(col,(1.-smoothstep(-.6,.6,sdf))*dye.a);
}
