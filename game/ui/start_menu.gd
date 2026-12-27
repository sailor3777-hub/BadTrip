extends Node3D
## Главное меню: DEATHMATCH > противники, счёт, время. Фоном сама арена.

const Carbon = preload("res://ui/carbon.gd")
const Rules = preload("res://core/rules.gd")
const Room = preload("res://world/test_room.gd")
const Body = preload("res://enemies/gunner_body.gd")
const HeroPick = preload("res://ui/hero_pick.gd")
const WIDTH := 480.0

var _cam := Camera3D.new()
var _body: Body
var _t := 0.0
const Link = preload("res://net/link.gd")
const WAIT := 8.0 # секунд ждём ответа сервера

var _home: Control
var _net: Control
var _nick: Carbon.Field
var _address: Carbon.Field
var _status: Label
var _link: Link
var _waited := 0.0
var _setup: Control
var _hero: Control
var _heroes: HeroPick
var _loading: Control
var _buttons := {}
var _sliders := {}


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Rules.load_saved()
	Rules.load_net()
	add_child(Room.new())
	_cam.fov = 60.0
	add_child(_cam)
	_cam.make_current()
	_show_hero()
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.2, 2.4, 24.0)
	lamp.light_color = Color(0.75, 0.85, 1.0)
	lamp.light_energy = 2.5
	lamp.omni_range = 6.0
	add_child(lamp)
	_process(0.0)

	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Title.new()
	title.position = Vector2(110, 90)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title)

	_home = _plate(ui)
	_home.get_child(0).add_child(_label("ОДИНОЧНАЯ ИГРА", 20))
	_button(_home, "DEATHMATCH", func() -> void: _open(_setup))
	_button(_home, "ТРЕНИРОВКА", func() -> void: _start(false))
	_home.get_child(0).add_child(_label("СЕТЕВАЯ ИГРА", 20))
	_button(_home, "ПОДКЛЮЧИТЬСЯ К СЕРВЕРУ", func() -> void: _open(_net))
	_home.get_child(0).add_child(_label("ТВОЙ БОЕЦ", 20))
	_button(_home, "ПЕРСОНАЖ", func() -> void: _open(_hero))
	_button(_home, "ВЫХОД", func() -> void: get_tree().quit())
	_setup = _plate(ui)
	_setup.get_child(0).add_child(_label("DEATHMATCH", 24))
	for key: String in Rules.PARAMS:
		var s := Carbon.LedSlider.new(Rules.PARAMS[key], Rules.value(key))
		s.value_changed.connect(func(v: float) -> void: Rules.put(key, v))
		_sliders[key] = s
		_setup.get_child(0).add_child(s)
	_button(_setup, "В БОЙ", func() -> void: _start(true))
	_button(_setup, "НАЗАД", func() -> void: _open(_home))
	_net = _plate(ui)
	var rows := _net.get_child(0)
	rows.add_child(_label("СЕТЕВАЯ ИГРА", 24))
	_nick = Carbon.Field.new("Имя", Rules.nick, 14)
	_address = Carbon.Field.new("Адрес сервера", Rules.address, 200)
	rows.add_child(_nick)
	rows.add_child(_address)
	_address.edit.text_submitted.connect(func(_t: String) -> void: _connect())
	_status = _label("", 18)
	_status.custom_minimum_size.y = 26
	rows.add_child(_status)
	_button(_net, "В СЕТЬ", _connect)
	_button(_net, "К МЕНЮ", func() -> void: _open(_home))
	_hero = _plate(ui)
	_hero.visible = false # сразу: иначе карточки соберут модели ещё до показа
	rows = _hero.get_child(0)
	rows.add_child(_label("ПЕРСОНАЖ", 24))
	var hint := _label("Таким тебя видят другие игроки по сети", 18)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	rows.get_child(0).add_child(hint)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_heroes = HeroPick.new(Rules.hero)
	_heroes.picked.connect(_pick_hero)
	rows.add_child(_heroes)
	_button(_hero, "ГОТОВО", func() -> void: _open(_home))
	_hero.size.x = rows.get_combined_minimum_size().x + 68
	for plate: Control in [_home, _setup, _net, _hero]:
		plate.size.y = plate.get_child(0).get_combined_minimum_size().y + 64
	_open(_home)
	if Rules.notice != "":
		_open(_net)
		_say(Rules.notice, true)
		Rules.notice = ""

	var black := ColorRect.new()
	black.color = Color("06120d")
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	var wait := _label("ЗАГРУЗКА…", 40)
	wait.add_theme_color_override("font_color", Carbon.LED)
	wait.set_anchors_preset(Control.PRESET_FULL_RECT)
	wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	black.add_child(wait)
	black.visible = false
	ui.add_child(black)
	_loading = black


func _process(delta: float) -> void:
	_t += delta
	_wait_server(delta)
	_cam.position = Vector3(sin(_t * 0.13) * 0.7, 1.55 + sin(_t * 0.21) * 0.08, 25.6)
	_cam.look_at(Vector3(0.9, 1.25, 20.0))


func _physics_process(delta: float) -> void:
	# Стоит, иногда вскидывает оружие.
	var aim := Vector3(-6.0, 1.4, 27.0) if fmod(_t, 11.0) > 6.0 else Vector3.INF
	_body.pose(delta, Vector3.ZERO, PI - 0.35, aim, 0.0)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _loading.visible:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	match event.physical_keycode:
		KEY_F11:
			Tuning.toggle_fullscreen()
		KEY_ESCAPE:
			_open(_home)


func _open(what: Control) -> void:
	for plate: Control in [_home, _setup, _net, _hero]:
		plate.visible = plate == what
	_hang_up()
	_say("", false)


func _pick_hero(kind: int) -> void:
	if kind == Rules.hero:
		return
	Rules.hero = kind
	Rules.save_net()
	_show_hero()


## Боец на фоне. Сменить вид готовому телу нельзя, поэтому каждый раз новое.
func _show_hero() -> void:
	if _body:
		_body.queue_free()
	_body = Body.new()
	_body.kind = Rules.hero
	_body.position = Vector3(2.6, 0, 21.5)
	add_child(_body)
	_body.setup(_body, 0.0)


# --- Подключение ---

func _say(text: String, bad: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Carbon.LED_RED if bad else Carbon.LED)


func _hang_up() -> void:
	if _link:
		_link.close()
		_link = null


func _connect() -> void:
	_hang_up()
	Rules.nick = _nick.edit.text.strip_edges()
	Rules.address = _address.edit.text.strip_edges()
	Rules.save_net()
	_say("ПОДКЛЮЧАЮСЬ…", false)
	_link = Link.new()
	_link.joined.connect(func(_who: Array) -> void: _link.to_server(Link.HELLO, [Link.VERSION, Rules.nick, Rules.hero]))
	_link.message.connect(_on_answer)
	_waited = 0.0
	if _link.join(Rules.address) != OK:
		_hang_up()
		_say("НЕВЕРНЫЙ АДРЕС", true)


func _wait_server(delta: float) -> void:
	if _link == null:
		return
	_link.poll()
	_waited += delta
	if _link and (_waited > WAIT or (_link.closed() and _waited > 0.1)):
		_hang_up()
		_say("СЕРВЕР НЕ ОТВЕЧАЕТ", true)


func _on_answer(_who: Array, op: int, data: PackedByteArray) -> void:
	if _link == null or Rules.online:
		return
	if op == Link.REFUSE:
		var why := Link.unpack(data, [TYPE_STRING])
		_hang_up.call_deferred()
		_say.call_deferred(why[0] if why else "СЕРВЕР ОТКАЗАЛ", true)
	elif op == Link.WELCOME:
		var w := Link.unpack(data, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_BOOL, TYPE_FLOAT])
		if w.is_empty():
			return
		Rules.welcome = {id = w[0], frags = w[1], weapons = w[2], tuning = w[3], kits = w[4], over = w[5], pause = w[6]}
		var held := _link
		_link = null # дальше связь ведёт net/client.gd, пока копим сообщения
		held.message.disconnect(_on_answer)
		held.hold = true
		Rules.online = held
		_load(true)


func _start(deathmatch: bool) -> void:
	_hang_up()
	Rules.online = null
	if deathmatch:
		Rules.save()
	_load(deathmatch)


func _load(deathmatch: bool) -> void:
	Rules.deathmatch = deathmatch
	_loading.visible = true
	# Два кадра, чтобы надпись успела появиться до тяжёлой загрузки.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().change_scene_to_file(Rules.GAME)


func _plate(ui: Node) -> Control:
	var plate := Carbon.Plate.new()
	plate.position = Vector2(110, 330)
	plate.size = Vector2(WIDTH, 100)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 34
	box.offset_right = -34
	box.offset_top = 32
	box.offset_bottom = -32
	box.add_theme_constant_override("separation", 18)
	plate.add_child(box)
	ui.add_child(plate)
	return plate


func _button(plate: Control, caption: String, action: Callable) -> void:
	var b := Carbon.LedButton.new(caption)
	b.custom_minimum_size.y = 54
	b.pressed.connect(action)
	plate.get_child(0).add_child(b)
	_buttons[caption] = b


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Carbon.label_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Carbon.ENGRAVE)
	return l


class Title extends Control:
	const Carbon = preload("res://ui/carbon.gd")

	func _draw() -> void:
		Carbon.glow_text(self, Vector2(0, 130), "BADTRIP", 130, Carbon.LED, 2.0)
