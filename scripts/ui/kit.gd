extends CanvasLayer

const INK := Color("153f3d")
const GREEN := Color("116855")
const PAPER := Color("fff5d8")
const OCHRE := Color("a05623")
const BLUE := Color("27516c")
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
	style.set_corner_radius_all(5)
	style.set_content_margin_all(margin)
	style.content_margin_top = margin*.65
	style.content_margin_bottom = margin*.65
	style.shadow_size = 4
	style.shadow_color = Color(0,0,0,.10)
	return style

func panel(parent: Control, bg := PAPER, margin := 14) -> PanelContainer:
	var node := PanelContainer.new()
	parent.add_child(node)
	node.add_theme_stylebox_override("panel",panel_style(bg,Color("957e51"),margin))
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
	n.add_theme_stylebox_override("normal",panel_style(GREEN if strong else Color("f5e8c7"),GREEN if strong else Color("b4a47f"),11))
	n.add_theme_stylebox_override("hover",panel_style(BLUE,INK,11))
	n.add_theme_stylebox_override("pressed",panel_style(INK,INK,11))
	n.add_theme_stylebox_override("disabled",panel_style(Color("e5ddc8"),Color("b9b29d"),11))
	n.add_theme_color_override("font_color",PAPER if strong else INK)
	n.add_theme_color_override("font_disabled_color",Color("736e61"))
	n.add_theme_color_override("font_hover_color",PAPER)
	n.add_theme_color_override("font_pressed_color",PAPER)
	if action.is_valid(): n.pressed.connect(action)
	return n

func choice(parent: Control, title: String, values: Array, selected: int, updated: Callable) -> OptionButton:
	var line := row(parent)
	grow(label(line,title))
	var opt := OptionButton.new()
	line.add_child(opt)
	opt.custom_minimum_size.x = 275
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
	anchor(frame,.5,.5,-w/2,-h/2,w/2,h/2)
	var body := col(frame,14)
	var line := row(body)
	grow(label(line,title,27))
	if close.is_valid(): button(line,"Закрыть   ×",close)
	body.add_child(HSeparator.new())
	page = scroll(body)
