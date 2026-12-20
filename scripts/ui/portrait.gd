extends Control

# Inked silhouettes sampled on a typographic grid. Each profile is drawn locally.
const PROFILES := [
	["5bfab0","b9f5d9","spikes",.76,1,"lab"],
	["87baff","c9d8ef","sweep",.72,2,"collar"],
	["ff9075","a24436","mane",.95,0,"fur"],
	["f6c566","dec997","crown",.82,3,"beard"],
	["ffcb62","de7545","bob",.83,0,"glasses"],
	["ff995e","eae3bf","bald",1.14,3,"beard"],
	["7ddffd","f2dc7d","tail",.78,1,"ribbon"],
	["71eacf","835648","band",.82,0,"headband"],
	["e5a5f2","f3f0d7","cap",.70,2,"bow"],
	["7bdc8b","dce7bc","hat",.75,1,"phones"],
	["87b5ff","966fd9","curls",.79,1,"glasses"],
	["ff9865","79493a","crop",1.01,2,"fur"],
	["ff94b1","9a5767","bob",.73,0,"phones"],
	["d0b4fe","cbd1ed","split",.71,2,"collar"],
	["ffcf7a","f9c95f","wave",.84,1,"sailor"],
	["9ebef8","d0d1cb","crop",.81,3,"headband"],
	["bded6f","a3cb38","melon",.9,0,"glasses"]]
var id := 0
var mood := 0
var time := 0.
var tick := 0.
var motion := true
var data: Array
var accent: Color
var hair: Color
var skin: Color
var blink := true
var scale_px := 5.
var progress := 1.
var scene_card := false
var transform_kind := ""
var last_mood := -1
var cells := []
var font := ThemeDB.fallback_font

func init(index: int, height: int, moving: bool, emotion := 0) -> void:
	id=index%PROFILES.size()
	mood=emotion
	motion=moving
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=height
	data=PROFILES[id]
	accent=Color(data[0])
	hair=Color(data[1])
	skin=Color("f9cc9e").darkened(.035*(id%5))
	if motion:
		modulate.a=0.
		create_tween().tween_property(self,"modulate:a",1.,.23)

func _process(dt: float) -> void:
	if not motion or not is_visible_in_tree(): return
	time+=dt
	tick+=dt
	if tick<.064: return
	tick=0
	blink=fmod(time+id*.37,3.8)>.16
	progress=clampf(time/1.35,0.,1.)
	queue_redraw()

func paint(x: float, y: float) -> Array:
	var dx: float=x/(data[3]*1.18)
	var a := absf(dx)
	var style: String=data[2]
	var suit: String=data[5]
	var ink := Color("082435")
	var out := []
	var r := dx*dx/182.+(y-1.)*(y-1.)/210.
	if y>11.+absf(x)*.25 and absf(x)<(y-9.)*2.7:
		var col := accent.darkened(.21+absf(x)*.014)
		if absf(x)<(21.-y)*.78: col=skin.darkened(.3)
		if suit=="fur" and y<19.+sin(x*2): col=Color("f5d7ae")
		if suit in ["collar","lab"] and absf(x)>4. and absf(x)<10. and y<19.: col=accent.lightened(.52)
		if suit=="sailor" and absf(y-21.+absf(x)*.48)<1.5: col=Color.WHITE
		if suit=="bow" and absf(x)<6. and absf(y-17.)<2.: col=Color("ff6989")
		out=[col,"#Xv/"]
	if suit in ["collar","lab"] and absf(x)>8. and absf(x)<14. and y>9.+absf(x)*.16: out=[accent,"//%"]
	if r<1. and y<15.-.43*a:
		out=[skin.darkened(clampf((dx+6.)*.017+maxf(y-7.,0.)*.03,0.,.42)),"@@##%++"]
		if a>11. or y>13.-.43*a: out=[skin.darkened(.48),"/#"]
		var slope: float=[0.,.18,-.21,.28,.05,.22,-.18][mood]
		var eye_y: float=1.+slope*(a-5.)+data[4]*.21
		if a>=2. and a<10. and absf(y-eye_y+2.35)<.75: out=[ink,"#%"]
		if a>=2. and a<=9. and absf(y-eye_y)<(1.35 if mood!=2 else 2.):
			out=[Color("f9ffed"),"@@#"]
			if absf(a-5.)<1.7: out=[accent.darkened(.52),"@#"]
			if absf(a-5.)<.85 or not blink or mood==1: out=[ink,"##"]
		if absf(dx+.8)<.7 and y>=3. and y<=5.: out=[skin.darkened(.51),"/"]
		var lip: float=8.-[.0,.38,.0,-.17,-.1,.18,-.25][mood]*a
		if a<4.2 and absi(roundi(y-lip))==0: out=[ink,"=-"]
		if mood==2 and a<2. and y>7. and y<10.: out=[ink,"O"]
		if suit=="glasses" and (absf(Vector2(a-5.3,y-1.).length()-4.3)<.66 or (a<2. and y==1.)): out=[accent,"#@"]
		if suit=="beard" and y>6. and y>11.-a*.46: out=[hair,"#%v"]
		if id==0 and absf(a-7.-sin(y*2.))<.55 and y>3. and y<8.: out=[ink,"/"]
	var hx := x
	var outer := hx*hx/244.+(y+3.)*(y+3.)/245.
	var edge := -5.+2.*sin(hx*.81+id)
	var strand := outer<1. and (y<edge or a>11.)
	match style:
		"spikes":
			strand = strand or (y< -7. and y> -22.+fposmod(x-y*.27,6.)*1.65 and absf(x-y*.23)<15.)
		"sweep","wave":
			strand = strand or (absf(x+y*.41)<14. and y< -6.+x*.20 and y> -17.+sin(x*.5)*2.)
		"mane","curls":
			strand = strand or (absf(x)>10.+sin(y)*1.5 and absf(x)<19.+sin(y*.7)*2. and y> -12. and y<19.-fposmod(x,5.))
		"bald": strand = outer<1. and a>12. and y> -6.
		"bob","tail":
			strand = strand or (a>11. and absf(x)<15. and y> -8. and y<10.+cos(x)*1.4)
			if style=="tail" and Vector2(x-14.,(y+8.)*.52).length()<6.: strand=true
		"split": strand=strand or (x<0. and x> -10. and y<5.+x*.83 and y> -15.)
		"melon": strand=outer<1.26 and (a>10. or y< -4. or y>8.)
		"crop": strand=outer<.88 and y<edge-2.
	if strand:
		var shadow := clampf(.27+.018*x+.15*sin(x*1.12+y*.4),0.,.65)
		if style=="split" and x>0.: shadow=.84
		if style=="spikes" and y< -13.: shadow=.12
		if style=="melon" and int(absf(x))%5<2: shadow=.52
		out=[hair.darkened(shadow),"@%#/"]
	if style=="crown" and absf(x)<15. and y< -6. and y> -19.+absf(sin(x*.52))*6.: out=[accent,"*+X"]
	if style in ["hat","cap"] and ((y< -8. and outer<1.13) or (y>= -9. and y< -6. and absf(x)<19.)): out=[accent,"##="]
	if suit=="headband" and absf(x)<15. and absf(y+5.-x*.14)<1.7: out=[accent,"==+"]
	if suit=="phones" and absf(absf(x)-12.)<2.5 and absf(y-1.)<4.: out=[accent,"O#"]
	if suit=="ribbon" and absf(x-12.)<4. and absf(y+13.)<3.: out=[accent,"Xx"]
	return out

func bake() -> void:
	cells.clear()
	last_mood=mood
	for y in range(-22,22):
		for x in range(-27,28):
			var cell := paint(x,y)
			if cell.is_empty(): continue
			var chars: String=cell[1]
			cells.append([Vector2(x,y),cell[0],chars[absi(x*13+y*7)%chars.length()]])

func _draw() -> void:
	if data.is_empty(): return
	if mood!=last_mood: bake()
	var unit := minf(size.y/45.,size.x/39.)
	var mid := size*.5
	var breathe := sin(time*2.5)*unit*.43
	draw_arc(mid,unit*19.,-.9+time*.12,3.5+time*.12,64,Color(accent,.24),1.5,true)
	draw_arc(mid,unit*17.,3.7,5.1,40,Color(accent,.62),2.,true)
	for k in 48:
		var v := Vector2.from_angle(k*TAU/48.)
		draw_line(mid+v*unit*19.5,mid+v*unit*(20. if k%4 else 20.8),Color(accent,.45))
	if scene_card:
		var px := int(unit*2.7)
		var stage := [["  ( ) ","   V  ","  /+\\ "," /~~~\\","'-----'"],[" _  _  "," | || |"," | || |","/|_||_|","| =@= |"],["   +   "," \\ | / ","  \\|/  ","  /|\\  "," / | \\ "]][id] as Array
		var drift := cos(time*2.2)*unit
		for y in stage.size():
			draw_string(font,Vector2(12.,size.y-63.+px*y+drift),stage[y],HORIZONTAL_ALIGNMENT_LEFT,-1,px,accent)
		for j in 3:
			var d:=fmod(float(j)*.34+time*.41,1.)
			draw_char(font,Vector2(24.+sin(d*9.)*8.,size.y-60.-d*36.),["o","*","/"][id],10,Color(accent,1.-d))
	var fade := 0.
	if transform_kind=="stone": fade=progress
	if transform_kind=="revive": fade=1.-progress
	for cell in cells:
		var xy: Vector2=cell[0]
		var pos := mid+xy*Vector2(.67,1.)*unit
		var tint: Color=cell[1]
		var ch: String=cell[2]
		if xy.y< -6.: pos.x+=sin(time*2.+xy.y*.13)*unit*.49*(1.-fade)
		if not blink and motion and xy.y>=0. and xy.y<3. and absf(xy.x)<8.: ch="-"; tint=Color("642e32")
		pos.y+=breathe*(1.-fade)
		if (xy.y+22.)/44.<fade:
			tint=Color("7e969f")
			if int(xy.x+xy.y*.46)%7==0: ch="/"; tint=tint.darkened(.72)
			if transform_kind=="revive": pos.y+=progress*progress*unit*23.*(1.+sin(xy.x))
		if unit>=3.:
			draw_rect(Rect2(pos-Vector2(0,unit*.85),Vector2(.65,1.)*unit),Color(tint,.21))
		draw_char(font,pos,ch,maxi(4,roundi(unit*1.31)),tint)
