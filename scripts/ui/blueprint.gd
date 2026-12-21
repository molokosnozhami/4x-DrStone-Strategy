extends Control

const DRAWINGS := {
	"fire":["    .      ' ","   .(  ) .   ","  (( )( ))   "," [========]  ","  | #  # |   ","__|______|__ "],
	"sail":["      |>     ","     /|\\     ","   /%%|#\\    ","  /___|__\\   "," \\========/  "," ~~~~~~ ~~~  "],
	"optics":["   __  __    ","--/  \\/  \\   ","+| () ||()|--","--\\__/\\__/   ","    \\  /     ","     ||      "],
	"metal":["    . * .    ","   /####\\    ","  | # * #|   ","  | ===  |   ","  |_____ |>> ","======\\______"],
	"revival":["    | |      ","    | |  .   ","   /   \\     ","  / + . \\    "," /~~~~~~~\\   "," \\_______/   "],
	"gears":["    _|_      ","  _/ + \\_    "," --|(@)|--   ","   \\_+_/  @  ","     |   /|\\ ","  ___|___ |  "],
	"power":["    ___      ","  /  +  \\    "," |   /   |   ","  \\ | | /    ","   [===]     ","    ---      "],
	"radio":[" ((  |  ))   ","  (  *  )    ","    /|\\      ","   /-+-\\     ","  / X|X \\    ","_/___|___\\__ "],
	"computer":[" .---------. "," | 0100101 | "," | >_    + | "," '---------' ","    _|_|_    "," __/:::::\\__ "],
	"flight":["     /\\      ","    /()\\     ","   |    |    ","   | [] |    ","  /|____|\\   ","  V  !!  V   "],
	"moon":["    .----.   ","  /  o  . \\  "," | *   O  |  "," |  .   . |  ","  \\  o   /   ","   '----'    "]}
const NOTES := {"fire":"Q = cmΔT","sail":"F = Δp · S","optics":"1/f = 1/u + 1/v","metal":"Q = λm","revival":"ΔN = +1","gears":"ω₁r₁ = ω₂r₂","power":"P = UI","radio":"c = λν","computer":"0100 + 0011","flight":"F = ma","moon":"v² = GM/r"}
var key := "fire"
var age := 0.
var moving := true

func _process(dt: float) -> void:
	if age>1.3 and not moving: return
	age+=dt
	queue_redraw()

func _draw() -> void:
	var shape: Array=DRAWINGS[key]
	var mid := size*.5
	var ink := Color("71ffcb")
	var font := ThemeDB.fallback_font
	var t := age if moving else 1.4
	draw_arc(mid,91,t*.32,t*.32+4.9,68,Color(ink,.3),1.3)
	for j in 24:
		var rot := Vector2.from_angle(j*TAU/24.)
		draw_line(mid+rot*94.,mid+rot*99.,Color(ink,.4))
	draw_string(font,Vector2(12,30),NOTES[key],HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
	for y in shape.size():
		for x in shape[y].length():
			var ch: String=shape[y][x]
			if ch==" ": continue
			var start := Vector2.from_angle(y*3.1+x*1.71)*155.
			var to := Vector2((x-6)*13,(y-2)*20)
			var f: float = smoothstep(.0,.67,t-.034*(x+y))
			var at := mid+start.lerp(to,f)
			if key in ["sail","flight"]: at.y+=sin(t*3.)*5.
			if key=="gears": at=mid+(at-mid).rotated(t*.74)
			var hot: bool= ch in ["+","!","~","*","0","1","#","@"]
			var color := ink.lerp(Color("ffba63"),(.75+.25*sin(t*6.+x)) if hot else 0.)
			if key=="radio" and ch in ["(",")"]: color.a=.5+.5*sin(t*4.-absf(x-5.))
			if key=="power": draw_circle(mid,36.,Color(1.,.84,.22,.006*f))
			draw_char(font,at,ch,22,Color(color,color.a*f))
