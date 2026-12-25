extends Control
## Сервер BadTrip: окно с условиями матча, сам матч крутится внутри. Запускает SERVER.bat.
## Без окна: godot --headless --path game res://server/server.tscn (сразу стартует с сохранёнными условиями).
## Условия можно задать и в строке запуска после "--": start players=6 frags=20 minutes=10 weapons=255 port=9999

const Carbon = preload("res://ui/carbon.gd")
const Rules = preload("res://core/rules.gd")
const Room = preload("res://world/test_room.gd")
const Director = preload("res://enemies/director.gd")
const NetMatch = preload("res://net/net_match.gd")
const Link = preload("res://net/link.gd")
const Arsenal = preload("res://weapons/arsenal.gd")

const PARAMS := { # как в Rules.PARAMS
	"players": ["Сколько игроков (люди и боты)", 4.0, 1.0, 9.0, 1.0, ""],
	"frags": ["Счёт для победы", 15.0, 1.0, 50.0, 1.0, ""],
	"minutes": ["Время матча", 10.0, 1.0, 30.0, 1.0, "мин"],
}
const LOG_LINES := 9

var values := {"players": 4.0, "frags": 15.0, "minutes": 10.0, "weapons": 0xFF, "mode": 0, "map": 0, "port": Link.PORT}
var world: Node3D
var match_node: NetMatch
var headless := DisplayServer.get_name() == "headless"

var _save := true # условия из строки запуска в файл не пишем
var _controls: Array[Control] = []
var _sliders := {}
var _guns: Array[Carbon.LedButton] = []
var _toggle: Carbon.LedButton
var _screen: Board
var _log: Array[String] = []
var _address := ""


func _ready() -> void:
	_load_config()
	var start_now := headless
	for arg in OS.get_cmdline_user_args():
		if arg == "start":
			start_now = true
		if arg.begins_with("quit="): # для проверок: закрыться самому
			get_tree().create_timer(arg.trim_prefix("quit=").to_float()).timeout.connect(get_tree().quit)
		var key := arg.get_slice("=", 0)
		if "=" in arg and values.has(key) and arg.get_slice("=", 1).is_valid_int():
			values[key] = arg.get_slice("=", 1).to_int()
			_save = false
	_check_values()
	Engine.max_fps = Engine.physics_ticks_per_second # чаще незачем, реже: пакеты пойдут пачками
	if not headless:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().disable_3d = true
		_build_window()
	if start_now:
		start()


# --- Условия ---

func _check_values() -> void:
	for key: String in PARAMS:
		values[key] = clampf(values[key], PARAMS[key][2], PARAMS[key][3])
	values.weapons = values.weapons & 0xFF if values.weapons & 0xFF else 0xFF
	values.mode = clampi(values.mode, 0, Rules.MODES.size() - 1)
	values.map = clampi(values.map, 0, Rules.MAPS.size() - 1)
	values.port = clampi(values.port, 1, 65535)


func _load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(Rules._path("server.cfg")) != OK:
		return
	for key: String in values:
		var v: Variant = cfg.get_value("server", key, values[key])
		if v is int or v is float:
			values[key] = float(v) if PARAMS.has(key) else int(v)


func _save_config() -> void:
	if not _save:
		return
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("server", key, values[key])
	if cfg.save(Rules._path("server.cfg")) != OK:
		push_warning("Не удалось сохранить условия сервера")


# --- Пуск и остановка ---

func start() -> void:
	if world:
		return
	_save_config()
	Rules.online = null
	Rules.deathmatch = true
	Rules.frags = int(values.frags)
	Rules.minutes = values.minutes
	Room.bare = true
	world = Node3D.new()
	world.name = "World"
	world.add_child(Room.new())
	var director := Director.new()
	director.name = "Director"
	director.manual = true
	world.add_child(director)
	match_node = NetMatch.new()
	match_node.name = "Match"
	match_node.players = int(values.players)
	match_node.weapons = values.weapons
	match_node.log_line.connect(_say)
	var err := match_node.open(values.port)
	if err != OK:
		world.free()
		world = null
		match_node = null
		_say("Порт %d занят: возможно, сервер уже запущен" % values.port)
		if headless:
			get_tree().quit(1)
		return
	world.add_child(match_node)
	add_child(world)
	_say("Сервер запущен: 0.0.0.0:%d, UDP и WebSocket" % values.port)
	_address = local_address()
	_say("Адрес для своей сети: " + _address)
	_show_state()


func stop() -> void:
	if world == null:
		return
	world.queue_free()
	world = null
	match_node = null
	_say("Сервер остановлен")
	_show_state()


## Адреса этого компьютера в домашней сети, без внутренних карт виртуальных машин.
## Настоящая сеть тоже может называться vEthernet, если Hyper-V подключён к ней напрямую.
static func local_address() -> String:
	var found: Array[String] = []
	for card: Dictionary in IP.get_local_interfaces():
		var title: String = (str(card.get("friendly", "")) + " " + str(card.get("name", ""))).to_lower()
		if ["vmware", "virtualbox", "default switch", "(nat)", "wsl", "docker", "loopback"].any(func(w: String) -> bool: return w in title):
			continue
		for a: String in card.addresses:
			if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.get_slice(".", 1).to_int() in range(16, 32)):
				found.append(a)
	return " или ".join(found.slice(0, 2)) if not found.is_empty() else "127.0.0.1"


func _say(text: String) -> void:
	var line := "%s  %s" % [Time.get_time_string_from_system(), text]
	print(line)
	_log.append(line)
	if _log.size() > LOG_LINES:
		_log.pop_front()
	if _screen:
		_screen.queue_redraw()


# --- Окно ---

func _build_window() -> void:
	var w := get_window()
	w.title = "BadTrip: сервер"
	w.mode = Window.MODE_WINDOWED
	w.borderless = true
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i(1120, 800)
	var room := DisplayServer.screen_get_usable_rect(w.current_screen)
	var k := minf(1.0, minf(room.size.x / 1200.0, room.size.y / 860.0)) if room.size.x > 0 else 1.0
	if DisplayServer.screen_get_dpi() >= 144:
		k = minf(1.5, minf(room.size.x / 1200.0, room.size.y / 860.0))
	w.size = Vector2i(Vector2(1120, 800) * k)
	w.position = room.position + (room.size - w.size) / 2
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var body := Header.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_corner("—", 1016.0, func() -> void: w.mode = Window.MODE_MINIMIZED)
	_corner("✕", 1064.0, func() -> void: get_tree().quit())

	var left := Carbon.Plate.new()
	left.position = Vector2(20, 64)
	left.size = Vector2(500, 716)
	add_child(left)
	var box := VBoxContainer.new()
	box.position = Vector2(32, 26)
	box.size = Vector2(436, 664)
	box.add_theme_constant_override("separation", 10)
	left.add_child(box)
	_choice(box, "ТИП ИГРЫ", "mode", Rules.MODES)
	_choice(box, "КАРТА", "map", Rules.MAPS)
	for key: String in PARAMS:
		var s := Carbon.LedSlider.new(PARAMS[key], values[key])
		s.value_changed.connect(func(v: float) -> void: values[key] = v)
		box.add_child(s)
		_controls.append(s)
		_sliders[key] = s
	box.add_child(_label("ДОСТУПНОЕ ОРУЖИЕ", 18))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for i in Arsenal.LIST.size():
		var b := Carbon.LedButton.new(Arsenal.LIST[i].name, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = values.weapons >> i & 1 == 1
		b.toggled.connect(func(on: bool) -> void:
			var mask: int = values.weapons | 1 << i if on else values.weapons & ~(1 << i)
			if mask == 0: # хотя бы один ствол нужен
				b.set_pressed_no_signal(true)
			else:
				values.weapons = mask
			b.queue_redraw())
		grid.add_child(b)
		_guns.append(b)
		_controls.append(b)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	_toggle = Carbon.LedButton.new("СТАРТ")
	_toggle.custom_minimum_size.y = 54
	_toggle.pressed.connect(func() -> void: stop() if world else start())
	box.add_child(_toggle)

	var right := Carbon.Plate.new()
	right.position = Vector2(540, 64)
	right.size = Vector2(560, 716)
	add_child(right)
	_screen = Board.new()
	_screen.server = self
	_screen.position = Vector2(30, 28)
	_screen.size = Vector2(500, 660)
	right.add_child(_screen)
	_show_state()


func _show_state() -> void:
	if _toggle == null:
		return
	_toggle.text = "СТОП" if world else "СТАРТ"
	_toggle.queue_redraw()
	for c in _controls: # на ходу условия не меняются
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE if world else Control.MOUSE_FILTER_STOP
		c.modulate = Color(1, 1, 1, 0.45) if world else Color.WHITE
	_screen.queue_redraw()


## Кнопка, которая по щелчку перебирает варианты.
func _choice(box: Control, title: String, key: String, list: Array) -> void:
	var b := Carbon.LedButton.new("%s: %s" % [title, list[values[key]][1]])
	b.pressed.connect(func() -> void:
		values[key] = (values[key] + 1) % list.size()
		b.text = "%s: %s" % [title, list[values[key]][1]]
		b.queue_redraw())
	box.add_child(b)
	_controls.append(b)


func _corner(sign_text: String, x: float, action: Callable) -> void:
	var b := Carbon.LedButton.new(sign_text)
	b.position = Vector2(x, 14)
	b.size = Vector2(36, 34)
	b.custom_minimum_size = Vector2(36, 34)
	b.pressed.connect(action)
	add_child(b)


func _label(text: String, size_px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Carbon.label_font())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Carbon.ENGRAVE)
	return l


## Корпус окна: карбон, заголовок, за который окно таскают.
class Header extends "res://ui/carbon.gd".Plate:
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.position.y < 60.0:
			get_window().start_drag()

	func _draw() -> void:
		draw_texture_rect(Carbon.weave(), Rect2(Vector2.ZERO, size), true)
		draw_polygon(PackedVector2Array([Vector2(size.x * 0.1, 0), Vector2(size.x * 0.6, 0), Vector2(size.x * 0.3, size.y), Vector2(0, size.y), Vector2(0, size.y * 0.3)]),
			PackedColorArray([Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.05)]))
		draw_line(Vector2(0, 1), Vector2(size.x, 1), Color(1, 1, 1, 0.3), 2.0)
		draw_string(Carbon.label_font(), Vector2(30, 42), "BADTRIP СЕРВЕР", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Carbon.ENGRAVE)


## Дисплей: состояние, бойцы, последние события.
class Board extends Control:
	const Carbon = preload("res://ui/carbon.gd")
	var server: Control
	var _next := 0.0

	func _process(delta: float) -> void:
		_next -= delta
		if _next <= 0.0:
			_next = 0.5
			queue_redraw()

	func _draw() -> void:
		Carbon.screen(self, Rect2(Vector2.ZERO, size))
		var f := Carbon.digit_font()
		var m: NetMatch = server.match_node
		var x := 18.0
		var wide := size.x - x * 2.0
		if m == null:
			draw_string(f, Vector2(x, 44), "ОСТАНОВЛЕН", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Carbon.WARN)
			draw_string(f, Vector2(x, 74), "ВЫБЕРИ УСЛОВИЯ И НАЖМИ СТАРТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Carbon.SCREEN_DIM)
		else:
			var s := maxi(ceili(m.pause_left if m.over else m.left), 0)
			@warning_ignore("integer_division")
			var time := "%d:%02d" % [s / 60, s % 60]
			draw_string(f, Vector2(x, 44), ("ПЕРЕРЫВ " if m.over else "ИДЁТ МАТЧ ") + time, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Carbon.SCREEN_TEXT)
			draw_string(f, Vector2(x, 74), "%s : %d   ЛЮДЕЙ %d   БОТОВ %d" % [server._address, server.values.port, m.humans(), m.fighters.size() - m.humans()], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Carbon.SCREEN_DIM)
			draw_string(f, Vector2(x, 112), "УБИЙСТВ  СМЕРТЕЙ", HORIZONTAL_ALIGNMENT_RIGHT, wide, 14, Carbon.SCREEN_DIM)
			var y := 140.0
			for one: RefCounted in m.table():
				draw_circle(Vector2(x + 6, y - 6), 5.0, one.color.lightened(0.25), true, -1.0, true)
				draw_string(Carbon.label_font(), Vector2(x + 24, y), one.name, HORIZONTAL_ALIGNMENT_LEFT, 170, 18, one.color.lightened(0.25))
				draw_string(f, Vector2(x + 200, y), "ЧЕЛОВЕК" if one.human else "БОТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Carbon.LED if one.human else Carbon.SCREEN_DIM)
				draw_string(f, Vector2(x, y), str(one.kills), HORIZONTAL_ALIGNMENT_RIGHT, wide - 78, 18, Carbon.SCREEN_TEXT)
				draw_string(f, Vector2(x, y), str(one.deaths), HORIZONTAL_ALIGNMENT_RIGHT, wide, 18, Carbon.SCREEN_TEXT)
				y += 28.0
		draw_line(Vector2(x, size.y - 246), Vector2(size.x - x, size.y - 246), Color("123124"), 2.0)
		for i in server._log.size():
			draw_string(f, Vector2(x, size.y - 220 + i * 25), server._log[i], HORIZONTAL_ALIGNMENT_LEFT, wide, 14, Carbon.SCREEN_DIM)
