extends CanvasLayer
## Панель настройки. В тренировке игра не останавливается: с открытой панелью можно бегать и прыгать.
## В матче открытая панель ставит всё на паузу.

const Carbon = preload("res://ui/carbon.gd")
const Rules = preload("res://core/rules.gd")
const WIDTH := 880.0

var _plate: Control
var _sliders := {}
var _hop: Carbon.LedButton
var _vsync: Carbon.LedButton
var _play: Carbon.LedButton
var _locked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_plate = Carbon.Plate.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_STOP
	_plate.anchor_left = 1.0
	_plate.anchor_right = 1.0
	_plate.anchor_top = 0.5
	_plate.anchor_bottom = 0.5
	_plate.offset_left = -WIDTH - 32
	_plate.offset_right = -32
	add_child(_plate)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 32
	box.offset_right = -32
	box.offset_top = 26
	box.offset_bottom = -28
	box.add_theme_constant_override("separation", 10)
	_plate.add_child(box)

	box.add_child(_label("НАСТРОЙКА УПРАВЛЕНИЯ", 24, Carbon.ENGRAVE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for key: String in Tuning.PARAMS:
		if Rules.online and not key in Tuning.PERSONAL:
			continue # движение и отдачу задаёт сервер
		if key == "enemies" and Rules.deathmatch:
			continue # в матче число противников выбрано в главном меню
		var s := Carbon.LedSlider.new(Tuning.PARAMS[key], Tuning.values[key])
		s.value_changed.connect(func(v: float) -> void: Tuning.set_value(key, v))
		s.drag_ended.connect(Tuning.save)
		_sliders[key] = s
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(s)

	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 14)
	box.add_child(toggles)
	_hop = _add_toggle(toggles, "АВТОПРЫЖОК", Tuning.auto_hop)
	_hop.toggled.connect(func(on: bool) -> void:
		Tuning.auto_hop = on
		Tuning.save())
	_vsync = _add_toggle(toggles, "ВЕРТ. СИНХРОНИЗАЦИЯ (+ЛАГ)", Tuning.vsync)
	_vsync.toggled.connect(func(on: bool) -> void:
		Tuning.vsync = on
		Tuning.changed.emit()
		Tuning.save())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	_play = _add_button(row, "ИГРАТЬ", func() -> void: set_open(false))
	_add_button(row, "СБРОС", _reset)
	_add_button(row, "ГЛАВНОЕ МЕНЮ", func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file(Rules.START_MENU))
	box.add_child(_label("WASD бег   ПРОБЕЛ прыжок   CTRL или C присед   Q / E наклон\nЛКМ огонь   ПКМ прицел   R перезарядка   1–8 или колесо: оружие   " + ("TAB счёт" if Rules.deathmatch else "T на старт") + "   ESC меню   F11 окно\nЧисло можно ввести руками: щёлкни по нему, набери, нажми ENTER", 15, Carbon.ENGRAVE))

	var h := box.get_combined_minimum_size().y + 54
	# Чуть выше центра, чтобы не закрывать приборы внизу.
	_plate.offset_top = -h * 0.5 - 60
	_plate.offset_bottom = h * 0.5 - 60
	set_open(false)


func set_open(open: bool) -> void:
	_plate.visible = open
	if Rules.deathmatch and not Rules.online: # сетевой матч никого не ждёт
		get_tree().paused = open
	get_node("../Player").mouse_look = not open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


## Матч кончился: дальше решает таблица счёта.
func lock() -> void:
	_plate.visible = false
	_locked = true


func _input(event: InputEvent) -> void:
	if Rules.deathmatch and event is InputEventKey and event.physical_keycode == KEY_TAB:
		return # в матче TAB показывает счёт
	var typing := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("menu") and typing is LineEdit:
		typing.text = "" # Esc во время ввода только отменяет ввод
		typing.release_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu") and not _locked:
		set_open(not _plate.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fullscreen"):
		Tuning.toggle_fullscreen()


func _reset() -> void:
	Tuning.reset()
	for key: String in _sliders:
		_sliders[key].set_quiet(Tuning.values[key])
	_hop.set_pressed_no_signal(Tuning.auto_hop)
	_hop.queue_redraw()
	_vsync.set_pressed_no_signal(Tuning.vsync)
	_vsync.queue_redraw()
	Tuning.save()


func _add_button(row: Control, caption: String, action: Callable) -> Carbon.LedButton:
	var b := Carbon.LedButton.new(caption)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	row.add_child(b)
	return b


func _add_toggle(row: Control, caption: String, on: bool) -> Carbon.LedButton:
	var b := Carbon.LedButton.new(caption, true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.button_pressed = on
	row.add_child(b)
	return b


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Carbon.label_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
