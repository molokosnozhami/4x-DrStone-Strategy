extends Node

const Game = preload("res://scripts/core/game_state.gd")
const Atlas = preload("res://scripts/world/map_view.gd")
const NONE := Vector2i(-999, -999)
const INK := Color("#172c29")
const INK_LIGHT := Color("#3d574a")
const PAPER := Color("#f4e8cc")
const MOSS := Color("#426b58")
const TEAL := Color("#80b5a2")
const GOLD := Color("#b17932")
const SAVE_PATHS := ["user://slot-1.save", "user://slot-2.save", "user://slot-3.save"]
const QUICK_PATH := "user://quick.save"
const AUTO_PATH := "user://auto.save"
const RULES = preload("res://scripts/core/faction_rules.gd")
const BIOME := {"water": "Воды", "plains": "Равнина", "forest": "Лес", "hills": "Холмы", "mountains": "Горы"}
const RESOURCE := {"food": "Пища", "wood": "Древесина", "stone": "Камень", "science": "Наука", "none": "Нет"}
const UNIT := {"scout": "Разведчик", "settler": "Поселенец", "guard": "Ополчение", "warrior": "Ополчение"}

var factions: Array = RULES.load_all()
var autosave_path := AUTO_PATH
var state
var atlas
var ui: Control
var selected := NONE
var active_unit := -1
var chosen_faction := 0
var seed_field: LineEdit
var status: Label
var metrics: Label
var details: Label
var title_label: Label
var faction_label: Label
var found_button: Button
var turn_button: Button
var recruit_button: Button
var slot_picker: OptionButton
var page := "menu"
var banner_path := ""
var event_text := ""


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = _make_theme()
	for option in ["atlas_cover.svg", "atlas_menu.svg", "menu_atlas.svg", "menu_background.svg", "atlas.svg"]:
		var path: String = "res://assets/" + option
		if ResourceLoader.exists(path):
			banner_path = path
			break
	_show_menu()


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	var fonts := SystemFont.new()
	fonts.font_names = PackedStringArray(["Noto Sans", "DejaVu Sans", "Liberation Sans"])
	t.default_font = fonts
	for pair in [["normal", "#e7d9b7"], ["hover", "#fbefcf"], ["pressed", "#91b5a0"], ["disabled", "#d0c6a9"], ["focus", "#a9ba8c"]]:
		t.set_stylebox(pair[0], "Button", _surface(Color(pair[1]), Color("#928669"), 6))
		t.set_stylebox(pair[0], "OptionButton", _surface(Color(pair[1]), Color("#928669"), 6))
	for c in ["Button", "OptionButton", "LineEdit"]:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			t.set_color(key, c, INK)
		t.set_color("font_disabled_color", c, Color("#6a6b60"))
	t.set_stylebox("normal", "LineEdit", _surface(Color("#fff4d8"), Color("#ae9d71"), 6))
	t.set_color("font_color", "Label", INK)
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 8)
	return t


func _surface(fill: Color, edge: Color, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 13
	s.content_margin_right = 13
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _clear_ui() -> void:
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	status = null


func _label(words: String, sizing: int = 16, color: Color = INK) -> Label:
	var n := Label.new()
	n.text = words
	n.add_theme_font_size_override("font_size", sizing)
	n.add_theme_color_override("font_color", color)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


func _wrap(words: String, sizing: int = 15, color: Color = INK) -> Label:
	var l := _label(words, sizing, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(words: String, call: Callable, strong: bool = false) -> Button:
	var n := Button.new()
	n.text = words
	n.custom_minimum_size.y = 39
	n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	n.pressed.connect(call)
	if strong:
		n.add_theme_stylebox_override("normal", _surface(Color("#aac2a0"), Color("#45614f"), 6))
		n.add_theme_stylebox_override("hover", _surface(Color("#c3d6af"), Color("#45614f"), 6))
	return n


func _panel(rect: Rect2, anchor: Vector2 = Vector2.ZERO, fill: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.offset_left = rect.position.x
	panel.offset_top = rect.position.y
	panel.offset_right = rect.end.x
	panel.offset_bottom = rect.end.y
	panel.add_theme_stylebox_override("panel", _surface(fill, Color("#a59369"), 10))
	ui.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	return box


func _menu_background() -> void:
	var base := ColorRect.new()
	base.color = Color("#e7dabc")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if banner_path.is_empty():
		return
	var art := TextureRect.new()
	art.texture = load(banner_path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _menu_shell(large: bool = false) -> VBoxContainer:
	_clear_ui()
	_menu_background()
	var left := _panel(Rect2(36, 34, 610 if large else 444, 80), Vector2.ZERO, Color("#f5ead1f2"))
	var folio := _label("ПОЛЕВОЙ АТЛАС   /   ПЕРВАЯ ЭКСПЕДИЦИЯ", 13, MOSS)
	left.add_child(folio)
	left.add_child(HSeparator.new())
	return left


func _show_menu() -> void:
	page = "menu"
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	if is_instance_valid(atlas):
		remove_child(atlas)
		atlas.queue_free()
		atlas = null
	var left := _menu_shell()
	left.add_child(_label("DR. STONE", 48))
	left.add_child(_label("Возрождение цивилизации", 22, MOSS))
	left.add_child(_wrap("Составьте первые карты нового мира. Разведайте местность, найдите ресурсы и заложите поселение."))
	left.add_child(_button("Новая экспедиция", _show_setup, true))
	var keep := _button("Продолжить с автосохранения", func(): _load(autosave_path))
	keep.disabled = not FileAccess.file_exists(autosave_path)
	left.add_child(keep)
	left.add_child(_button("Загрузить партию", _show_load))
	left.add_child(_button("Об игре и управление", _show_help))
	left.add_child(_button("Настройки", _show_settings))
	left.add_child(_button("Выход", func(): get_tree().quit()))
	status = _wrap("Прототип 0.1  /  Одиночная игра без интернета", 13, INK_LIGHT)
	left.add_child(status)


func _show_setup() -> void:
	page = "setup"
	var left := _menu_shell(true)
	left.add_child(_label("Выбор цивилизации", 28))
	var group := ButtonGroup.new()
	for i in range(factions.size()):
		var identity := i
		var f: Dictionary = factions[i]
		var faction_button := _button(str(f.name) + "  ·  " + str(f.leader), func(): chosen_faction = identity)
		faction_button.toggle_mode = true
		faction_button.button_group = group
		faction_button.button_pressed = chosen_faction == i
		left.add_child(faction_button)
		left.add_child(_label(str(f.summary), 13, INK_LIGHT))
	left.add_child(_label("Seed карты: 24 × 16 гексов", 14, MOSS))
	seed_field = LineEdit.new()
	seed_field.placeholder_text = "Пусто = случайный мир"
	seed_field.max_length = 11
	left.add_child(seed_field)
	var row := HBoxContainer.new()
	left.add_child(row)
	row.add_child(_button("К журналу", _show_menu))
	row.add_child(_button("Начать экспедицию", _new_from_form, true))
	status = _wrap("", 14)
	left.add_child(status)


func _new_from_form() -> void:
	var value := seed_field.text.strip_edges()
	if not value.is_empty() and not value.is_valid_int():
		status.text = "Seed должен быть целым числом."
		return
	var number := randi_range(1, 2147483647) if value.is_empty() else value.to_int()
	if number < -2147483648 or number > 2147483647:
		status.text = "Допустимый диапазон: −2147483648…2147483647."
		return
	begin(number, chosen_faction)


func begin(seed_value: int, faction: int) -> void:
	state = Game.new()
	state.start_game(seed_value, faction)
	event_text = "Выберите своего разведчика или поселенца, затем укажите новую клетку."
	_show_game()


func _show_load() -> void:
	page = "load"
	var left := _menu_shell()
	left.add_child(_label("Архив экспедиций", 25))
	for i in range(SAVE_PATHS.size()):
		var path: String = SAVE_PATHS[i]
		var control := _button("Слот %d" % [i + 1], func(): _load(path))
		control.disabled = not FileAccess.file_exists(path)
		left.add_child(control)
	var quick := _button("Быстрое сохранение", func(): _load(QUICK_PATH))
	quick.disabled = not FileAccess.file_exists(QUICK_PATH)
	left.add_child(quick)
	var autosave := _button("Автосохранение", func(): _load(autosave_path))
	autosave.disabled = not FileAccess.file_exists(autosave_path)
	left.add_child(autosave)
	left.add_child(_button("Назад", _show_menu))
	status = _wrap("", 14)
	left.add_child(status)


func _show_help() -> void:
	page = "help"
	var left := _menu_shell(true)
	left.add_child(_label("Полевой журнал", 29))
	left.add_child(_wrap("После окаменения мир предстоит открыть заново. Исследуйте гексы, основывайте поселения, собирайте припасы и наблюдайте, как соперники строят свои лагеря. Побеждает цивилизация, первой накопившая 30 науки.", 16))
	left.add_child(_wrap("ЛКМ — осмотр гекса и выбор своего отряда. ПКМ — перемещение. С — камера к выбранному гексу. Пробел — следующий ход. F5 и F9 — быстрое сохранение и загрузка.", 15))
	left.add_child(_wrap("Камера: WASD или стрелки — панорама, Q/E — поворот, колесо — масштаб. Дополнительные механики и сетевой режим в этой версии отсутствуют.", 15))
	left.add_child(_wrap("Независимый фанатский прототип. Персонажи и мир принадлежат правообладателям Dr. Stone. Иллюстрации и 3D-оформление оригинальные.", 14, INK_LIGHT))
	left.add_child(_button("Назад", _show_menu))


func _show_settings() -> void:
	page = "settings"
	var left := _menu_shell()
	left.add_child(_label("Настройки экрана", 26))
	left.add_child(_button("Окно / полный экран", _toggle_fullscreen))
	left.add_child(_wrap("Vulkan используется по умолчанию. На старых видеокартах можно запустить отдельный режим Compatibility, как показано в README.", 15))
	left.add_child(_button("Назад", _show_menu))


func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if get_window().mode == Window.MODE_FULLSCREEN:
		get_window().mode = Window.MODE_WINDOWED
	else:
		get_window().mode = Window.MODE_FULLSCREEN


func _load(path: String) -> void:
	var candidate = Game.new()
	if not candidate.load_game(path):
		_feedback("Не удалось открыть сохранение.")
		return
	state = candidate
	event_text = "Экспедиция восстановлена из сохранения."
	_show_game()


func _show_game() -> void:
	page = "game"
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_ui()
	if is_instance_valid(atlas):
		remove_child(atlas)
		atlas.queue_free()
	atlas = Atlas.new()
	add_child(atlas)
	atlas.cell_clicked.connect(_click_cell)
	active_unit = -1
	selected = NONE
	for unit: Dictionary in state.units:
		if int(unit.get("owner", -1)) == 0:
			active_unit = int(unit.id)
			selected = unit.cell
			break

	var head := HBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 14
	head.offset_right = -14
	head.offset_top = 12
	ui.add_child(head)
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.add_theme_stylebox_override("panel", _surface(Color("#efe3c9f5"), Color("#a59369")))
	head.add_child(paper)
	var head_row := HBoxContainer.new()
	paper.add_child(head_row)
	faction_label = _label("", 17)
	head_row.add_child(faction_label)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(gap)
	metrics = _label("", 16)
	head_row.add_child(metrics)

	var inspector := _panel(Rect2(-302, 70, 288, 220), Vector2(1, 0), Color("#f4e8ccf5"))
	inspector.add_child(_label("АТЛАС   /   НАБЛЮДЕНИЯ", 12, MOSS))
	title_label = _label("", 20)
	inspector.add_child(title_label)
	details = _wrap("", 15, INK_LIGHT)
	inspector.add_child(details)
	found_button = _button("Основать поселение", _found, true)
	inspector.add_child(found_button)
	recruit_button = _button("Поселенец · 12 пищи / 5 дерева", _recruit)
	inspector.add_child(recruit_button)
	inspector.add_child(_button("Центрировать камеру", _focus_cell))

	var bottom := _panel(Rect2(14, -110, 510, 96), Vector2(0, 1), Color("#f4e8ccf5"))
	status = _wrap(event_text, 14)
	status.custom_minimum_size.y = 34
	bottom.add_child(status)
	var actions := HBoxContainer.new()
	bottom.add_child(actions)
	actions.add_child(_button("Меню", _show_menu))
	slot_picker = OptionButton.new()
	for i in range(SAVE_PATHS.size()):
		slot_picker.add_item("Слот %d" % [i + 1])
	actions.add_child(slot_picker)
	actions.add_child(_button("Сохранить", func(): _save(SAVE_PATHS[slot_picker.selected])))
	actions.add_child(_button("Загрузить", func(): _load(SAVE_PATHS[slot_picker.selected])))
	var next := _panel(Rect2(-236, -73, 222, 59), Vector2(1, 1))
	turn_button = _button("Следующий ход  ›", _end_turn, true)
	next.add_child(turn_button)
	_refresh()


func _refresh() -> void:
	atlas.refresh(state, selected)
	var f: Dictionary = factions[clampi(int(state.selected_faction), 0, 2)]
	faction_label.text = str(f.name)
	var m: Dictionary = state.resources
	metrics.text = "Ход %d   ·   Пища %d   ·   Дерево %d   ·   Камень %d   ·   Наука %d" % [
		state.turn, int(m.get("food", 0)), int(m.get("wood", 0)), int(m.get("stone", 0)), int(m.get("science", 0))]
	var tile: Dictionary = state.world.get(selected, {})
	var current := _selected_unit()
	var lines := PackedStringArray()
	title_label.text = "Неизвестный гекс"
	if not tile.is_empty() and bool(state.discovered.get(selected, false)):
		title_label.text = BIOME.get(str(tile.get("biome")), "Гекс")
		lines.append("Координаты: %d / %d" % [selected.x, selected.y])
		var res := str(tile.get("resource", "none"))
		if res.is_empty():
			res = "none"
		lines.append("На местности: " + str(RESOURCE.get(res, res)))
		if not bool(state.visible.get(selected, false)):
			lines.append("Видели раньше, сейчас вне обзора.")
		for s: Dictionary in state.settlements:
			if s.cell == selected and (s.owner == 0 or bool(state.visible.get(selected, false))):
				lines.append(str(s.name))
	if not current.is_empty():
		lines.append("%s · движение: %d" % [UNIT.get(str(current.kind), str(current.kind)), int(current.moves)])
		lines.append("ПКМ по гексу — отдать приказ.")
	details.text = "\n".join(lines)
	var playing: bool = str(state.phase) == "playing"
	found_button.disabled = not playing or current.is_empty() or str(current.get("kind")) != "settler"
	recruit_button.disabled = not playing or int(m.get("food", 0)) < 12 or int(m.get("wood", 0)) < 5
	turn_button.disabled = not playing
	if not playing:
		_feedback("Экспедиция победила." if state.phase == "won" else "Экспедиция завершилась поражением.")


func _selected_unit() -> Dictionary:
	for unit: Dictionary in state.units:
		if unit.id == active_unit and unit.owner == 0:
			return unit
	return {}


func _click_cell(cell: Vector2i, alternate: bool) -> void:
	if page != "game" or not state.world.has(cell):
		return
	if alternate:
		if state.move_unit(active_unit, cell):
			var unit := _selected_unit()
			selected = unit.get("cell", cell)
			_feedback("Отряд переместился.")
		else:
			_feedback("Ход невозможен: проверьте маршрут и запас движения.")
	else:
		var previous := active_unit
		selected = cell
		active_unit = -1
		var candidates: Array[int] = []
		for unit: Dictionary in state.units:
			if unit.cell == cell and unit.owner == 0:
				candidates.append(int(unit.id))
		if not candidates.is_empty():
			active_unit = candidates[(candidates.find(previous) + 1) % candidates.size()]
	_refresh()


func _found() -> void:
	if not state.found_settlement(active_unit):
		_feedback("Здесь нельзя основать поселение.")
	else:
		active_unit = -1
		_feedback("Основано поселение. Оно приносит припасы каждый ход.")
	_refresh()


func _recruit() -> void:
	if state.recruit_settler():
		_feedback("Поселенец готов на свободной клетке своего поселения.")
	else:
		_feedback("Нужно свободное поселение и достаточно припасов.")
	_refresh()


func _end_turn() -> void:
	if state.phase != "playing":
		return
	state.end_turn()
	if state.save_game(autosave_path):
		_feedback("Ход %d начался. Партия сохранена автоматически." % state.turn)
	else:
		_feedback("Ход %d начался, но автосохранение не удалось." % state.turn)
	_refresh()


func _save(path: String) -> void:
	if state.save_game(path):
		_feedback("Партия сохранена.")
	else:
		_feedback("Не удалось записать сохранение.")


func _feedback(message: String) -> void:
	event_text = message
	if is_instance_valid(status):
		status.text = message


func _focus_cell() -> void:
	if selected != NONE and atlas.has_method("focus_cell"):
		atlas.focus_cell(selected)


func _unhandled_key_input(event: InputEvent) -> void:
	if page != "game" or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE: _end_turn()
		KEY_F5: _save(QUICK_PATH)
		KEY_F9: _load(QUICK_PATH)
		KEY_C: _focus_cell()
		_: return
	get_viewport().set_input_as_handled()
