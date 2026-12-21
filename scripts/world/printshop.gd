extends RefCounted

# A pattern specifies the material under each letter. Glyphs are rasterized
# once per silhouette/pose, not one draw call per character per frame.
const ALLOY := {
	"w":"efffff","s":"a8c6df","b":"6886a9","d":"344565","k":"18283e",
	"t":"23e5cd","a":"ffa845","l":"fff5ae","o":"b45b32","c":"3c838c",
	"h":"577071","m":"263841","r":"84999e","n":"b9c9c8","g":"b59a6a",
	"1":"165953","2":"247469","3":"33ab8a","4":"62cca3","5":"95d6a5"
}
# Columns, low bit on top. Dense types for metal and masonry, open types for leaves.
const TYPE := [
	[62,65,93,85,94],[20,127,20,127,20],[62,81,73,69,62],
	[54,73,73,73,54],[127,2,12,2,127],[126,9,9,9,126],
	[20,8,62,8,20],[3,4,120,4,3],[63,64,56,64,63],
	[7,24,96,24,7],[65,34,28,34,65],[6,9,73,48,72],
	[36,36,36,36,36],[28,34,34,34,28],[62,65,65,65,62]
]
const PATTERNS := {
	"scout":[
		"       sws","     swwwwss","    swwsbsssb","   bssbdddksbb",
		"   sbktttwwttd","   bakccctttcd","   dbbddkkkbb","  ddbsssswwwb",
		" bsssbcttttcsbd","bwssbddbswskbssb","sbbbdassbdbkdbsa",
		"dbsdkasbtttdksbd","abbkdbsccctkkbbd","dbbkdbbbbbbdksso",
		"dsskoaaaalaokbbd"," kddbsdkdkbskdd","   ksbdddbsbk",
		"   dbsdk kdbb","   bsbk   bsd","   bdbd   dbb","   kbdk   dbd",
		"  kdbbk   kbbdd","  oaaok   koaaa"],
	"warrior":[
		"        aa        w","       aaa        s","     sswsssb     sw",
		"    bssbsbsbb    sb","    bdkkakkdb    sb","    dbsdbdbbd    sb",
		"    kbddbdddk    sb"," bssbsbsssbbsbd  sb","sbbbbddaaadbbssb sb",
		" aaaaabbbbbbdbdd sb","aabbbaabssbbkdbb sb","abtdtbadbbbdkdsbbaa",
		"abdwdbaaaalak kddb","abtdtbadkkddk    o"," asbbabsbdbsk    a",
		"  aaadbbk dbb","    dbsd  dbb","    ddbk  kbd","   obbbk  kbbo"],
	"builder":["   aaag     gnng","  allag     ghhg"," aaaaaoo     g",
		"  hggah      g","  bghh       g"," ggaabg     sg"," ggabbbg   ggg",
		" ghbbbgggggh g"," ghbbbbh     g"," ghhgghh","  obbbb","  bhhbb",
		"  bb bb","  bh bh"," ohh hho"],
	"worker":["  gggg"," gllaaa","ggggaaog","  hggh","  hggh   gg",
		"  tcch  gmg"," gttccggmgg"," gcccbggg"," gghgggh","  hbbbh",
		"  hh bh","  hh hh"," ggh hgg"],
	"scientist":["    n  s","  snnnsn","  nnwwss","  bttttb      s",
		"  nnggg      st","   nsbh     stt"," nnsctns    sss"," nnscblss   h",
		" nnsbn nswssh"," snscbs   ssg"," snwgbs"," swwbbs"," nwnhbs",
		" ssbh sb","  bb  bh"," dbb  bbd"],
	"engineer":["   obbb","  baaaao","  hhggh    r r","  haggb    rrr",
		"  gghh      r"," bbbggbh    r"," sbboobsb   r"," bbbboobbhhhg",
		" hhboobh    r"," ghbaabh"," aabbbbh","  bb bh","  bh hh"," ohh hho"],
	"cart":["  nnnnnnn"," ngnnnngng"," ngssnngng"," ogggggggo  g",
		" aaggggaaogggo"," hhhhghhh"," gmmg  gmmg"," mhhm  mhhm"," gmmg  gmmg"],
	"ship":[
		"         laao","         gao","        sg","       wngw","      wssgww",
		"     wssbgwsb","    wwwsbgwwsb","   wwssbbgnsssb","  sssssddgnssbbb",
		"   bbbbddgdddd","         g     ag","gggaagggggggggggo"," ogmoogmoogmooom",
		"  mmggggooooomm","   mmmmmmmmmm","  ccccttttccccc"],
	"city":[
		"        taa","        go","        g","       ngn","      nnsgs",
		"     nssgggb","    nnsggggbb    g","   nnnsggogggb  ngg",
		"  nssggggoggggbngggb"," sssooggggooooggggggb"," ggooommmmgoogoooooob",
		" hghlaagggmlghghllggh"," hghllahmhmhghgmlahgh"," mghhhghmmmhhmghhhghm",
		" mmmmmgm mggmmmmmmmm","    ggg    gggg"],
	"mill":["  bn    bb","  hh    hh","  rh    hh","  rh   nrh","  hh  nrhh",
		" nnnnnrrrhh"," rhhlhhllhm"," rhhahhaahm"," hhhhhhhhmm"," mmmmmmmmmm"],
	"camp":["       aa","       o","      oag","     oaoog","    aoogmog",
		"   oaaommmog","  oaaogmgmmog"," oaaogmmgmmmgg","oaoogmmmgmmmmgg",
		"gmogmmmmgm  mmg","mmghhhhmgg  ggm"],
	"statue":["     nr","    nnrh","    rrhm","    hrhm","  nnrhhrh"," rrhhrhnrh",
		" rhhrrhhrh"," rhhrrrhmm","  hrhhrhm","   rrhhm","   rhhhm","   rh rh",
		"  nrh hm","  rh  hm"," rhh  rh","hhhmmhhhm"],
	"ruin":[" nr        h"," rrr      nr"," rhr      rh"," rhh   n  rh"," hhm  rrh hh",
		" rrrhnrhhhhr"," rhhhhmrrrhh"," hrhm  mrhhm"," hhhm  mhhhm"," mrrm  mrhmm",
		"hmhhm  mhhmrhm","hhmmm  mmmmhm"]
}
var cache: Dictionary={}

func stamp(key: String, variant: int, step: int) -> Texture2D:
	var id:=key+str(variant)+"/"+str(step)
	if cache.has(id): return cache[id]
	var leafy:=key in ["pine","palm","bush"]
	var rows: Array
	if leafy:
		rows=canopy(key,variant)
	elif key in ["hill","peak","cave"]:
		rows=boulder(key,variant)
	else:
		rows=PATTERNS.get(key,PATTERNS.scout)
	var width:=0
	for line in rows: width=maxi(width,line.length())
	var canvas:=Image.create((width+2)*6,rows.size()*8,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234+variant
	for y in rows.size():
		var line: String=rows[y]
		for x in line.length():
			var ch:=line[x]
			if ch==" ": continue
			var color:=Color(ALLOY[ch])
			if ch=="t" and variant>0: color=Color(["ffc065","fc9074","81c5ff","e6adaf"][variant%4])
			var index:=rng.randi_range(0,5)
			if leafy: index=rng.randi_range(6,10)
			elif ch in ["a","l","t"]: index=12 if y%2==0 else 0
			elif ch in ["h","m","r","n"]: index=rng.randi_range(0,11)
			var columns: Array=TYPE[index]
			var off:=0
			if y>=rows.size()-5 and step!=0:
				off=step*(1 if x<width/2 else -1)*mini(4,y-rows.size()+5)
			var start:=Vector2i((x+1)*6+off,y*8)
			var base:=color.darkened(.68 if leafy else .70)
			base.a=.64 if leafy else .95
			canvas.fill_rect(Rect2i(start,Vector2i(6,8)),base)
			color=color.darkened(rng.randf_range(0.,.26 if leafy else .14))
			for col in 5:
				for bit in 7:
					if int(columns[col]) & (1<<bit):
						canvas.set_pixel(start.x+col,start.y+bit,color)
						if not leafy and key in ["scout","warrior","ship"]:
							canvas.set_pixel(start.x+col+1,start.y+bit,color.darkened(.18))
	canvas.generate_mipmaps()
	cache[id]=ImageTexture.create_from_image(canvas)
	return cache[id]

func canopy(kind: String, variant: int) -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=998+variant*7
	var rows: Array=[]
	var height:=12 if kind=="bush" else 29
	var span:=10 if kind=="pine" else 12
	for y in height:
		var line:=""
		for x in range(-span,span+1):
			var d:=absf(x+sin(y*.22+variant)*.65)
			var edge:=y*.26+1.6-sin((y+d*.45)*1.24)*1.75
			var leaf:=d<edge+rng.randf_range(-1.,1.) and y<24
			if kind=="bush": leaf=d<sin(y*.28)*10.+rng.randf_range(-2.,2.)
			if kind=="palm": leaf=absf(y-5.-d*d*.049)<4.-d*.13+2.*sin(d*1.6+variant)
			if leaf and rng.randf()>.08:
				var light:=3.+sin(y*1.24-d*.66)+rng.randf_range(-1.,1.)-x*.08-y*.044
				line+=str(clampi(roundi(light),1,5))
			elif kind!="bush" and y>6 and d<1.38: line+="h" if x<0 else "m"
			else: line+=" "
		rows.append(line)
	return rows

func boulder(kind: String, variant: int) -> Array:
	var rows: Array=[]
	var height:=25 if kind=="peak" else 14
	for y in height:
		var line:=""
		for x in range(-15,16):
			var ridge:=sin(x*.66+variant)+.51*sin(x*1.74)
			var edge:=absf(x+2.)*(1.55 if height>14 else .69)+ridge*1.6
			if y<edge or y>height-1-absf(x)*.13 or (kind=="cave" and absf(x)<5. and y>7.+.15*x*x):
				line+=" "
			else:
				var shade:=2.-x*.14+sin(y*.97+x*.48+variant)+ridge*.57-y*.06
				line+="n" if y<5 and height>14 else "mhrn"[clampi(floori(shade),0,3)]
		rows.append(line)
	return rows
