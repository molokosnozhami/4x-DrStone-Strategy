extends CanvasLayer

const INK := Color("ecf7ff")
const GREEN := Color("65f1c4")
const PAPER := Color("0c1a2c")
const OCHRE := Color("ffc777")
const BLUE := Color("95dafa")
var prefs := {"blur":2,"alpha":1,"motion":1,"density":1,"quality":1,"lite":0,"style":0,"audio":1}
var previous_stats := {}
var ui := Control.new()
var modal: Control
var page: VBoxContainer
var globe := ColorRect.new()
var scale_ui := 1.0

func setup() -> void:
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(globe)
	globe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	globe.material = ShaderMaterial.new()
	globe.material.shader = preload("res://shaders/globe.gdshader")

func reset(front: bool) -> void:
	for node in ui.get_children():
		if node!=globe:
			ui.remove_child(node)
			node.queue_free()
	globe.visible = front
	modal = null

func panel_style(bg: Color, edge: Color, margin := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(margin)
	style.content_margin_top = margin*.65
	style.content_margin_bottom = margin*.65
	style.shadow_size = 4
	style.shadow_color = Color(0,0,0,.10)
	return style

func panel(parent: Control, bg := PAPER, margin := 14) -> PanelContainer:
	var node := PanelContainer.new()
	parent.add_child(node)
	if prefs.lite or not parent in [ui,modal]:
		node.add_theme_stylebox_override("panel",panel_style(bg,Color("335569"),margin))
	else:
		var style := panel_style(Color.TRANSPARENT,Color.TRANSPARENT,margin)
		style.shadow_color=Color(0,0,0,.43)
		style.shadow_size=11
		style.set_corner_radius_all(21)
		node.add_theme_stylebox_override("panel",style)
		var glass := preload("res://scripts/ui/glass.gd").new()
		node.add_child(glass)
		glass.setup(node,bg,prefs)
	return node

func anchor(n: Control, x: float,y: float, left: int,top: int,right: int,bottom: int) -> void:
	n.anchor_left = x
	n.anchor_right = x
	n.anchor_top = y
	n.anchor_bottom = y
	n.offset_left = left
	n.offset_top = top
	n.offset_right = right
	n.offset_bottom = bottom

func col(parent: Control, gap := 7) -> VBoxContainer:
	var node := VBoxContainer.new()
	parent.add_child(node)
	node.add_theme_constant_override("separation",gap)
	return node

func row(parent: Control, gap := 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	parent.add_child(node)
	node.add_theme_constant_override("separation",gap)
	return node

func grow(node: Control) -> void:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func label(parent: Control, title: String, points := 17, color := INK, wrap := false) -> Label:
	var node := Label.new()
	parent.add_child(node)
	node.text = title
	node.add_theme_color_override("font_color",color)
	node.add_theme_font_size_override("font_size",roundi(points*scale_ui))
	if wrap:
		grow(node)
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node

func button(parent: Control, title: String, action: Callable, strong := false, hint := "", enabled := true) -> Button:
	var n := Button.new()
	parent.add_child(n)
	n.text = title
	n.tooltip_text = hint
	n.disabled = not enabled
	n.focus_mode = Control.FOCUS_NONE
	n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	n.add_theme_font_size_override("font_size",roundi(17*scale_ui))
	n.add_theme_stylebox_override("normal",panel_style(GREEN if strong else Color("1d394ae6"),GREEN if strong else Color("3c6176"),11))
	n.add_theme_stylebox_override("hover",panel_style(BLUE,INK,11))
	n.add_theme_stylebox_override("pressed",panel_style(Color("c9f8ff"),INK,11))
	n.add_theme_stylebox_override("disabled",panel_style(Color("182937"),Color("294253"),11))
	n.add_theme_color_override("font_color",PAPER if strong else INK)
	n.add_theme_color_override("font_disabled_color",Color("8099ae"))
	n.add_theme_color_override("font_hover_color",PAPER)
	n.add_theme_color_override("font_pressed_color",PAPER)
	if action.is_valid(): n.pressed.connect(action)
	if enabled and prefs.motion and not prefs.lite:
		n.mouse_entered.connect(hover.bind(n,1.025))
		n.mouse_exited.connect(hover.bind(n,1.))
	return n

func choice(parent: Control, title: String, values: Array, selected: int, updated: Callable) -> OptionButton:
	var line := row(parent)
	grow(label(line,title))
	var opt := OptionButton.new()
	line.add_child(opt)
	opt.custom_minimum_size.x = 275
	for key in ["normal","hover","focus","pressed"]:
		opt.add_theme_stylebox_override(key,panel_style(Color("163349") if key=="normal" else Color("235367"),Color("305970"),7))
	for v in values: opt.add_item(v)
	opt.select(selected)
	opt.item_selected.connect(updated)
	return opt

func scroll(parent: Control) -> VBoxContainer:
	var box := ScrollContainer.new()
	parent.add_child(box)
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := col(box,9)
	grow(list)
	return list

func dialog(title: String, close: Callable, w := 820, h := 724) -> void:
	if modal!=null:
		ui.remove_child(modal)
		modal.queue_free()
	modal = ColorRect.new()
	modal.color = Color(.035,.12,.13,.61)
	ui.add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := panel(modal,PAPER,25)
	if prefs.motion:
		frame.pivot_offset=Vector2(w,h)*.5
		frame.scale=Vector2.ONE*.967
		frame.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(frame,"scale",Vector2.ONE,.19)
	anchor(frame,.5,.5,-w/2,-h/2,w/2,h/2)
	var body := col(frame,14)
	var line := row(body)
	grow(label(line,title,27))
	if close.is_valid(): button(line,"Закрыть   ×",close)
	body.add_child(HSeparator.new())
	page = scroll(body)


func hover(n: Button, target: float) -> void:
	n.pivot_offset=n.size*.5
	n.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(n,"scale",Vector2.ONE*target,.115)

func portrait(parent: Control, id: int, height: int, mood := 0) -> Control:
	var face := preload("res://scripts/ui/portrait.gd").new()
	parent.add_child(face)
	face.init(id,height,prefs.motion>0 and not prefs.lite,mood)
	return face

func meter(parent: Control, value: float, maximum: float, tint: Color) -> void:
	var bar := ProgressBar.new()
	parent.add_child(bar)
	bar.custom_minimum_size.y=5
	bar.show_percentage=false
	bar.add_theme_stylebox_override("background",panel_style(Color("274052"),Color.TRANSPARENT,0))
	bar.add_theme_stylebox_override("fill",panel_style(tint,tint,0))
	bar.max_value=maxf(maximum,1.)
	bar.value=value
	if prefs.motion:
		bar.value=value*.68
		bar.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(bar,"value",value,.32)

func stat_tile(parent: Control, title: String, amount: float, suffix: String, tint: Color) -> void:
	var tile := panel(parent,Color("142b40"),10)
	grow(tile)
	var stack := col(tile,0)
	label(stack,title,13,tint)
	var count := label(stack,"",19)
	var old: float=previous_stats.get(title,amount)
	previous_stats[title]=amount
	var show_number := func(v: float): count.text=("%.1f"%v if title in ["НАУКА","ТРУД"] else str(roundi(v)))+suffix
	show_number.call(amount)
	if old!=amount and prefs.motion: count.create_tween().tween_method(show_number,old,amount,.26)
