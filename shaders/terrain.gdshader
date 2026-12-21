shader_type spatial;
render_mode unshaded;
#include "res://shaders/type.gdshaderinc"
uniform float density=1.0;
uniform float motion=1.0;
uniform float zoom=7.6;
uniform sampler2D biomes : filter_linear, repeat_disable;
varying vec2 world;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
float dice(vec2 p){
	vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise2(vec2 p){
	vec2 i=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(dice(i),dice(i+vec2(1.,0.)),f.x),
	           mix(dice(i+vec2(0.,1.)),dice(i+1.),f.x),f.y);
}
// Horizontal interpolation is done by the sampler. Adjacent odd-r rows
// have different origins, so mix them only after the half-cell shift.
vec4 field(vec2 p){
	vec2 cr=p/vec2(1.7320508,1.5);
	vec2 dims=vec2(textureSize(biomes,0));
	float row=floor(cr.y);
	float parity=mod(row,2.);
	vec2 a=vec2(cr.x-.5*parity,row);
	vec2 b=vec2(cr.x-.5*(1.-parity),row+1.);
	return mix(texture(biomes,(a+.5)/dims),texture(biomes,(b+.5)/dims),fract(cr.y));
}
// Analytic strokes of v, y, / and | avoid broken one-pixel stems when
// the orthographic zoom is not an integer multiple of the bitmap font.
float grass(vec2 st,float shape){
	float y=st.y;
	float center=.49+.058*sin(y*5.+shape*22.);
	float gap=abs(st.x-center);
	if(shape<.32){
		gap=abs(gap-max(0.,.39-y*.82));
	}else if(shape<.61){
		gap=abs(gap-max(0.,.44-y*.49));
	}else{
		gap=abs(st.x-center-(shape-.8)*(y-.45)*2.3);
	}
	float stroke=1.-smoothstep(.038,.174,gap);
	return stroke*smoothstep(-.05,.08,y)*(1.-smoothstep(.84,1.,y));
}
void fragment(){
	float t=TIME*motion;
	vec2 p=world;
	float patchy=noise2(p*1.73);
	float detail=noise2(p*6.3);
	vec2 drift=vec2(patchy-.5,noise2(p*1.8+17.)-.5)*.51+(detail-.5)*.18;
	vec4 data=field(p+drift);
	float seen=smoothstep(.04,.81,data.r);
	float land=data.g/max(.001,data.r);
	float sun=data.b/max(.001,data.r);
	float tile=data.a*10./max(.001,data.r);
	// Small freshwater pools are decoration within meadow cells.
	float pool=noise2(p*.51)+.12*(detail-.5)+.23*(patchy-.5);
	if(tile>.75 && tile<1.38 && data.r>.94){
		land=min(land,.49+(.71-pool)*3.1+smoothstep(.12,.45,abs(tile-1.)));
	}
	// The phase follows the ground when panning. Choose a coarser font only
	// at distant zooms so waves and blades stay legible.
	float lod=zoom<9.5?1.:(zoom<17.? .62:(zoom<32.? .36:.17));
	vec2 face=(VIEW_MATRIX*vec4(p.x,0.,p.y,0.)).xy*vec2(1.,-1.);
	vec2 uv=face*vec2(18.5,10.9)*density*lod;
	uv.x+=.43*sin(floor(uv.y)*11.);
	vec2 cell=floor(uv);
	float h=dice(cell);
	float r=dice(cell+21.);
	vec2 st=fract(uv);
	float wind=sin(p.x*3.1+t*1.7+p.y*1.7+patchy*3.);
	vec3 ground=vec3(.024,.068,.088);
	vec3 ink=vec3(.31,.57,.53);
	float mask=0.;
	float strength=(.20+.59*h)*(.47+.62*patchy+.32*detail);
	if(land<.49){
		ground=vec3(.029,.049,.097);
		float wave=sin(cell.y+cell.x*.24+t*1.4);
		st.y+=.10*sin(t+cell.x*.25);
		int mark=r>.974?16:(h>.74?1:(r>.27?2:0));
		mask=glyph(st,mark);
		strength=(.12+.55*smoothstep(-.12,1.,wave))*(.21+.75*h);
		ink=mix(vec3(.24,.36,.63),vec3(.41,.84,.83),smoothstep(.20,.49,land));
		if(land>.43) strength+=.32;
	}else{
		vec2 blade=st;
		blade.y+=.19*(r-.5);
		blade.x+=(.21*wind+.22*(r-.5))*(1.-blade.y);
		int mark=-1;
		if(tile>4.65 && tile<5.4){
			mark=h>.79?1:(r>.49?2:11);
			ink=vec3(.92,.67,.36);
		}else if(tile>5.6 && tile<7.5){
			ink=vec3(.56,.78,.85);
			if(h>.86) mark=8;
		}else if(tile>8.6){
			ink=vec3(.32,.68,.71);
			if(r>.55) mark=1;
		}else if(tile>2.65 && tile<4.5){
			ink=vec3(.47,.54,.49);
			if(h>.73) mark=7;
		}
		mask=mark<0?grass(blade,r):glyph(blade,mark);
		strength*=.93+.09*wind;
		if(h>.990 && r>.36){
			mask=glyph(st,r>.88?16:(r>.63?8:6));
			ink=r>.88?vec3(1.,.89,.44):vec3(.85,1.,.98);
			strength=.89+.23*sin(4.*t+cell.y);
			ground+=ink*.17*max(0.,1.-length(st-.5)*1.8);
		}
	}
	vec3 col=ground+ink*mask*strength;
	// Distant atlas: keep biome borders legible as tree sprites drop out.
	float far_view=smoothstep(21.,34.,zoom);
	vec3 relief=land<.49?vec3(.045,.15,.25):ink*.44;
	if(land>.49 && abs(tile-2.)<.47) relief=vec3(.031,.153,.127);
	col=mix(col,relief+ink*mask*.26,far_view);
	col=mix(vec3(.023,.046,.078),col,seen*sun);
	if(!OUTPUT_IS_SRGB) col=pow(max(col,vec3(0.)),vec3(2.2));
	ALBEDO=col;
}
