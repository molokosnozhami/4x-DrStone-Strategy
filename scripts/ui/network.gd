extends Control

# Nodes wrap across the page, links follow the same prerequisites as the simulation.
const LAYOUT := {
	"fire":Vector2(0,0),"optics":Vector2(1,0),"revival":Vector2(2,0),"sail":Vector2(3,0),
	"metal":Vector2(0,1),"gears":Vector2(1,1),"power":Vector2(2,1),"radio":Vector2(3,1),
	"computer":Vector2(3,2),"flight":Vector2(2,2),"moon":Vector2(1,2)}
var scale_factor := 1.0
var dots := {}
var links := []
var route := []

func setup(host: CanvasLayer, game: RefCounted, chain: Array) -> void:
	custom_minimum_size.y = 182*scale_factor
	route = chain
	for key in game.eco.tech:
		var t: Dictionary = game.eco.tech[key]
		var need: String = game.eco.missing(game.me,key,true)
		var known: bool = key in game.me.known
		var goal: bool = game.me.target==key
		var short_name: String = {"moon":"Луна","flight":"Ракета","computer":"Вычислитель"}.get(key,t.name)
		var dot: Button = host.button(self,short_name,host.pin.bind(key),false,t.name+" · "+t.effect+("\nНужно · "+need if not known and need else ""))
		dot.add_theme_font_size_override("font_size",roundi(15*scale_factor))
		var bg := Color("206655") if known else (Color("996520") if need=="" or game.me.research==key else Color("253f55"))
		var style: StyleBoxFlat = host.panel_style(bg,Color("53ffca") if goal else Color("567890"),7)
		if goal: style.set_border_width_all(3)
		dot.add_theme_stylebox_override("normal",style)
		dots[key] = dot
		for source in t.prev: links.append([source,key])
	resized.connect(place)
	place()

func place() -> void:
	for key in dots:
		var at: Vector2 = LAYOUT[key]
		dots[key].position = Vector2(at.x*size.x/4+5,at.y*63*scale_factor+6)
		dots[key].size = Vector2(size.x/4-17,37*scale_factor)
	queue_redraw()

func _draw() -> void:
	for pair in links:
		var a: Vector2 = dots[pair[0]].get_rect().get_center()
		var b: Vector2 = dots[pair[1]].get_rect().get_center()
		var tint := Color("52deb0") if pair[0] in route and pair[1] in route else Color("b69f79")
		var points := PackedVector2Array([a,b])
		if absf(a.x-b.x)>size.x*.30 or (a.x!=b.x and a.y!=b.y):
			var level := a.y+29*scale_factor
			points = PackedVector2Array([a,Vector2(a.x,level),Vector2(b.x,level),b])
		draw_polyline(points,tint,2.4,true)
