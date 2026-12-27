extends HBoxContainer
## Карточки бойцов для окна «ПЕРСОНАЖ»: по одной на каждую строку Body.LOOKS.
## Живые модели собираются при первом показе, а пока окно закрыто, не рисуются и не обсчитываются.

signal picked(kind: int)

const Carbon = preload("res://ui/carbon.gd")
const Body = preload("res://enemies/gunner_body.gd")
const ROOM := 1632.0 # столько места под карточки на экране 1920
const GAP := 20
const CARD := Vector2(340, 500)

var cards: Array[Card] = []


func _init(chosen: int) -> void:
	add_theme_constant_override("separation", GAP)
	var n := Body.LOOKS.size()
	for kind in n:
		var c := Card.new(kind)
		c.custom_minimum_size = Vector2(minf(CARD.x, (ROOM - GAP * (n - 1)) / n), CARD.y)
		c.pressed.connect(func() -> void: choose(kind))
		cards.append(c)
		add_child(c)
	_mark(chosen)


func _ready() -> void:
	visibility_changed.connect(_wake)
	get_viewport().size_changed.connect(_fit)
	_wake()


func choose(kind: int) -> void:
	_mark(kind)
	picked.emit(kind)


func _mark(kind: int) -> void:
	for c in cards:
		c.chosen = c.kind == kind
		c.queue_redraw()


func _wake() -> void:
	var on := is_visible_in_tree()
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for c in cards:
		c.wake(on)
	_fit()


## Кадр модели в настоящих точках экрана: иначе на большом мониторе она мыльная.
func _fit() -> void:
	if not is_visible_in_tree():
		return
	var k := get_viewport().get_screen_transform().get_scale().x
	for c in cards:
		c.view.size = Vector2i(c.glass().size * k)


class Card extends BaseButton:
	const Carbon = preload("res://ui/carbon.gd")
	const Body = preload("res://enemies/gunner_body.gd")

	var kind: int
	var chosen := false
	var view := SubViewport.new()
	var body: Body
	var _picture := TextureRect.new()
	var _about := Label.new()
	var _rig: Node3D
	var _t := 0.0

	func _init(which: int) -> void:
		kind = which
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		view.own_world_3d = true
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_picture)
		_about.text = Body.LOOKS[kind][1]
		_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_about.add_theme_font_override("font", Carbon.label_font())
		_about.add_theme_font_size_override("font_size", 17)
		_about.add_theme_color_override("font_color", Color("b4bac0"))
		add_child(_about)
		resized.connect(_place)

	func glass() -> Rect2:
		return Rect2(12, 12, custom_minimum_size.x - 24, 376)

	func _place() -> void:
		_picture.position = glass().position
		_picture.size = glass().size
		_about.position = Vector2(16, 430)
		_about.size = Vector2(size.x - 32, size.y - 436)

	func wake(on: bool) -> void:
		if on and body == null:
			_build()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

	func _build() -> void:
		var env := Environment.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.66, 0.70, 0.76)
		env.ambient_light_energy = 0.55
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.15
		var we := WorldEnvironment.new()
		we.environment = env
		view.add_child(we)
		# Камера и свет качаются вокруг бойца вместе: повернуть его самого нельзя, он начнёт переступать.
		_rig = Node3D.new()
		_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		view.add_child(_rig)
		var cam := Camera3D.new()
		cam.fov = 28.0
		cam.position = Vector3(0, 1.0, 4.2)
		cam.rotation.x = -0.02
		_rig.add_child(cam)
		for row: Array in [[Vector3(-1.6, 2.6, 2.6), Color(1.0, 0.96, 0.9), 2.4], [Vector3(2.2, 1.2, 2.2), Color(0.6, 0.8, 1.0), 1.2], [Vector3(1.3, 2.4, -2.0), Color(0.4, 1.0, 0.9), 3.0]]:
			var lamp := OmniLight3D.new()
			lamp.position = row[0]
			lamp.light_color = row[1]
			lamp.light_energy = row[2]
			lamp.omni_range = 7.0
			_rig.add_child(lamp)
		body = Body.new()
		body.kind = kind
		view.add_child(body)
		body.setup(body, PI) # лицом к камере
		_picture.texture = view.get_texture()
		_process(0.0)

	func _process(delta: float) -> void:
		_t += delta
		_rig.rotation.y = sin(_t * 0.5) * 0.6

	func _physics_process(delta: float) -> void:
		if body:
			body.pose(delta, Vector3.ZERO, PI, Vector3.INF, 0.0)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.45 if chosen else 0.3))
		Carbon.screen(self, glass())
		if chosen:
			Carbon.glow_box(self, r, Carbon.LED, 2.0)
		else:
			Carbon.glow_box(self, r, Color("8a9096") if is_hovered() else Color("3c4146"), 0.0) # бирюзовая рамка только у выбранной
		var c := Vector2(28, 410)
		draw_circle(c, 8.0, Color("121416"), true, -1.0, true)
		if chosen:
			for g: float in [13.0, 10.0]:
				draw_circle(c, g, Color(Carbon.LED, 0.15), true, -1.0, true)
		draw_circle(c, 5.0, Carbon.LED if chosen else Color("26383a"), true, -1.0, true)
		if chosen:
			Carbon.glow_text(self, Vector2(48, 417), Body.LOOKS[kind][0], 21, Carbon.LED)
		else:
			draw_string(Carbon.label_font(), Vector2(48, 417), Body.LOOKS[kind][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("b4bac0"))
