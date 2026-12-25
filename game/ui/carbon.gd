extends RefCounted
## Карбон, алюминий и светодиоды: общие элементы интерфейса.

const LED := Color("19f0d8")
const LED_RED := Color("ff2a2a")
const ENGRAVE := Color("8a9096")
const SCREEN_TEXT := Color("8dffc4")
const SCREEN_DIM := Color("4e9c78")
const WARN := Color("ffb020")
const FLASH_MS := 180

static var _weave: ImageTexture
static var _label_font: SystemFont
static var _digit_font: SystemFont


static func label_font() -> Font:
	if _label_font == null:
		_label_font = SystemFont.new()
		_label_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "sans-serif"])
	return _label_font


static func digit_font() -> Font:
	if _digit_font == null:
		_digit_font = SystemFont.new()
		_digit_font.font_names = PackedStringArray(["Consolas", "monospace"])
	return _digit_font


## Плетение twill 2×2, один бесшовный тайл 24×24.
static func weave() -> Texture2D:
	if _weave == null:
		var cell := 6
		var img := Image.create(cell * 4, cell * 4, false, Image.FORMAT_RGB8)
		for y in cell * 4:
			for x in cell * 4:
				@warning_ignore("integer_division")
				var horizontal := (x / cell + y / cell) % 4 < 2
				var across := float((y if horizontal else x) % cell) + 0.5
				var k := sin(across / cell * PI)
				var top := Color("2a2e32") if horizontal else Color("202327")
				img.set_pixel(x, y, Color("0a0b0c").lerp(top, k))
		_weave = ImageTexture.create_from_image(img)
	return _weave


static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	var e := r.end
	ci.draw_polygon(
		PackedVector2Array([r.position, Vector2(e.x, r.position.y), e, Vector2(r.position.x, e.y)]),
		PackedColorArray([top, top, bottom, bottom]))


static func glow_text(ci: CanvasItem, pos: Vector2, text: String, size: int, color: Color, power := 1.0) -> void:
	for w: int in [10, 6, 3]:
		ci.draw_string_outline(label_font(), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, w, Color(color, 0.09 * power))
	ci.draw_string(label_font(), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func glow_box(ci: CanvasItem, r: Rect2, color: Color, power := 1.0, radius := 5) -> void:
	for w: int in [9, 6, 4]:
		var halo := StyleBoxFlat.new()
		halo.draw_center = false
		halo.border_color = Color(color, 0.09 * power)
		halo.set_border_width_all(w)
		halo.set_corner_radius_all(radius + w)
		ci.draw_style_box(halo, r.grow(w * 0.5))
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = color
	line.set_border_width_all(2)
	line.set_corner_radius_all(radius)
	ci.draw_style_box(line, r)


static func screen(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, Color("06120d"))
	var y := r.position.y + 3.0
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color("123124", 0.45), 1.0)
		y += 4.0
	vgrad(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.01))
	ci.draw_line(r.position, Vector2(r.end.x, r.position.y), Color(0, 0, 0, 0.9), 2.0)
	ci.draw_line(Vector2(r.position.x, r.end.y), r.end, Color(1, 1, 1, 0.16), 1.0)


static func torx(ci: CanvasItem, c: Vector2, angle: float) -> void:
	ci.draw_circle(c + Vector2(0, 1), 7.0, Color(0, 0, 0, 0.6), true, -1.0, true)
	ci.draw_circle(c, 6.0, Color("17191b"), true, -1.0, true)
	ci.draw_arc(c, 5.5, PI * 1.1, PI * 1.9, 16, Color(1, 1, 1, 0.4), 1.0, true)
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		pts.append(c + Vector2.from_angle(a + angle) * 3.6 * (0.80 + 0.20 * cos(6.0 * a)))
	ci.draw_colored_polygon(pts, Color("020203"))


## Карбоновая пластина с фаской и четырьмя шурупами.
class Plate extends Control:
	const Carbon = preload("res://ui/carbon.gd")

	func _init() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(3), Color(0, 0, 0, 0.45))
		draw_texture_rect(Carbon.weave(), r, true)
		draw_polygon(
			PackedVector2Array([Vector2(size.x * 0.1, 0), Vector2(size.x * 0.65, 0), Vector2(size.x * 0.35, size.y), Vector2(0, size.y), Vector2(0, size.y * 0.3)]),
			PackedColorArray([Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.05)]))
		draw_line(Vector2(0, 1), Vector2(size.x, 1), Color(1, 1, 1, 0.3), 2.0)
		draw_line(Vector2(1, 0), Vector2(1, size.y), Color(1, 1, 1, 0.1), 1.0)
		draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Color(0, 0, 0, 0.9), 2.0)
		var m := 12.0
		Carbon.torx(self, Vector2(m, m), 0.2)
		Carbon.torx(self, Vector2(size.x - m, m), 0.75)
		Carbon.torx(self, Vector2(m, size.y - m), 0.5)
		Carbon.torx(self, Vector2(size.x - m, size.y - m), 0.05)


## Алюминиевая кнопка. Клавиатурный фокус отключён: пробел в игре занят прыжком.
class LedButton extends BaseButton:
	const Carbon = preload("res://ui/carbon.gd")
	var text := ""
	var indicator := false
	var _flash_until := 0

	func _init(caption: String, with_indicator := false) -> void:
		text = caption
		indicator = with_indicator
		toggle_mode = with_indicator
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 44)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
		pressed.connect(_flash)

	func _flash() -> void:
		_flash_until = Time.get_ticks_msec() + Carbon.FLASH_MS
		_cool()

	func _cool() -> void:
		queue_redraw()
		if Time.get_ticks_msec() < _flash_until: # после долгого кадра таймер может сработать раньше срока
			get_tree().create_timer(Carbon.FLASH_MS / 1000.0 + 0.02).timeout.connect(_cool)

	func _draw() -> void:
		var down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED] and is_pressed() and not toggle_mode
		var hot := down or Time.get_ticks_msec() < _flash_until
		var color: Color = Carbon.LED_RED if hot else Carbon.LED
		var power := 2.0 if is_hovered() or hot else 1.0
		var r := Rect2(Vector2(0, 1 if hot else 0), size - Vector2(0, 1))
		Carbon.vgrad(self, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color("5e646a"), Color("3c4146"))
		Carbon.vgrad(self, Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5)), Color("3c4146"), Color("2a2e32"))
		var y := r.position.y + 2.0
		while y < r.end.y:
			draw_line(Vector2(2, y), Vector2(r.end.x - 2, y), Color(1, 1, 1, 0.025), 1.0)
			y += 2.0
		Carbon.glow_box(self, r, color, power)
		var fs := 18
		var w := Carbon.label_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (size.x - w) * 0.5
		if indicator:
			x = 48.0
			var c := Vector2(26, r.position.y + r.size.y * 0.5)
			draw_circle(c, 8.0, Color("121416"), true, -1.0, true)
			if button_pressed:
				for g: float in [13.0, 10.0]:
					draw_circle(c, g, Color(color, 0.15), true, -1.0, true)
				draw_circle(c, 5.0, color, true, -1.0, true)
			else:
				draw_circle(c, 5.0, Color("26383a"), true, -1.0, true)
		Carbon.glow_text(self, Vector2(x, r.position.y + r.size.y * 0.5 + 6.5), text, fs, color, power)


## Строка для ввода на тёмном дисплее, с подписью сверху.
class Field extends Control:
	const Carbon = preload("res://ui/carbon.gd")
	var caption: String
	var edit := LineEdit.new()

	func _init(title: String, text: String, limit: int) -> void:
		caption = title
		custom_minimum_size = Vector2(0, 66)
		edit.text = text
		edit.max_length = limit
		edit.context_menu_enabled = false
		edit.set_anchors_preset(Control.PRESET_FULL_RECT)
		edit.offset_top = 28
		edit.offset_left = 10
		edit.offset_right = -10
		for part: String in ["normal", "focus"]:
			edit.add_theme_stylebox_override(part, StyleBoxEmpty.new())
		edit.add_theme_font_override("font", Carbon.digit_font())
		edit.add_theme_font_size_override("font_size", 20)
		edit.add_theme_color_override("font_color", Carbon.SCREEN_TEXT)
		edit.add_theme_color_override("caret_color", Carbon.LED)
		edit.focus_entered.connect(queue_redraw)
		edit.focus_exited.connect(queue_redraw)
		edit.text_submitted.connect(func(_t: String) -> void: edit.release_focus())
		add_child(edit)

	func _draw() -> void:
		draw_string(Carbon.label_font(), Vector2(2, 20), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("b4bac0"))
		var box := Rect2(0, 28, size.x, size.y - 28)
		Carbon.screen(self, box)
		if edit.has_focus():
			Carbon.glow_box(self, box, Carbon.LED, 1.0, 2)


## Ползунок: гравированная подпись, дисплей со значением, светящаяся дорожка.
class LedSlider extends Control:
	const Carbon = preload("res://ui/carbon.gd")
	signal value_changed(value: float)
	signal drag_ended

	var caption: String
	var unit: String
	var lo: float
	var hi: float
	var step: float
	var value: float
	var _drag := false
	var _hover := false
	var _edit: LineEdit

	func _init(params: Array, current: float) -> void:
		caption = params[0]
		lo = params[2]
		hi = params[3]
		step = params[4]
		unit = params[5]
		value = current
		custom_minimum_size = Vector2(0, 54)
		mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hover = false; queue_redraw())

	func _ready() -> void:
		_edit = LineEdit.new()
		_edit.visible = false
		_edit.max_length = 6
		_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_edit.context_menu_enabled = false
		for part: String in ["normal", "focus"]:
			_edit.add_theme_stylebox_override(part, StyleBoxEmpty.new())
		_edit.add_theme_font_override("font", Carbon.digit_font())
		_edit.add_theme_font_size_override("font_size", 18)
		_edit.add_theme_color_override("font_color", Carbon.SCREEN_TEXT)
		_edit.add_theme_color_override("caret_color", Carbon.LED)
		_edit.text_submitted.connect(func(_t: String) -> void: _edit.release_focus())
		_edit.focus_exited.connect(_finish_typing)
		_edit.visibility_changed.connect(queue_redraw)
		add_child(_edit)

	## Щелчок по дисплею: число набирается руками.
	func _start_typing() -> void:
		_edit.position = Vector2(size.x - 124, 1)
		_edit.size = Vector2(124, 26)
		_edit.text = ("%.0f" if step >= 1.0 else "%.1f") % value
		_edit.visible = true
		_edit.grab_focus()
		_edit.select_all()

	func _finish_typing() -> void:
		if not _edit.visible:
			return
		_edit.visible = false
		var typed := _edit.text.strip_edges().replace(",", ".")
		if typed.is_valid_float(): # пусто или буквы: остаётся прежнее
			_apply(typed.to_float())
			drag_ended.emit()

	func set_quiet(v: float) -> void:
		value = v
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.position.y < 28.0 and event.position.x > size.x - 124.0:
				_start_typing()
			elif event.button_index == MOUSE_BUTTON_LEFT and (event.pressed or _drag):
				_drag = event.pressed
				if _drag:
					_set_from_x(event.position.x)
				else:
					drag_ended.emit()
				queue_redraw()
			elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_apply(value + (step if event.button_index == MOUSE_BUTTON_WHEEL_UP else -step))
				drag_ended.emit()
			accept_event()
		elif event is InputEventMouseMotion and _drag:
			_set_from_x(event.position.x)
			accept_event()

	func _set_from_x(x: float) -> void:
		_apply(lerpf(lo, hi, clampf((x - 10.0) / (size.x - 20.0), 0.0, 1.0)))

	func _apply(v: float) -> void:
		v = clampf(snappedf(v, step), lo, hi)
		if not is_equal_approx(v, value):
			value = v
			value_changed.emit(value)
			queue_redraw()

	func _draw() -> void:
		draw_string(Carbon.label_font(), Vector2(2, 20), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("b4bac0"))
		var box := Rect2(size.x - 124, 1, 124, 26)
		Carbon.screen(self, box)
		var shown := ("%.0f" if step >= 1.0 else "%.1f") % value
		if unit != "":
			shown += " " + unit
		if not _edit.visible:
			draw_string(Carbon.digit_font(), Vector2(box.position.x, 20), shown, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, Carbon.SCREEN_TEXT)

		var y := 41.0
		var x := lerpf(10.0, size.x - 10.0, (value - lo) / (hi - lo))
		var color: Color = Carbon.LED_RED if _drag else Carbon.LED
		var power := 2.0 if _hover or _drag else 1.0
		draw_line(Vector2(6, y), Vector2(size.x - 6, y), Color("050606"), 7.0)
		draw_line(Vector2(6, y + 4), Vector2(size.x - 6, y + 4), Color(1, 1, 1, 0.14), 1.0)
		for w: float in [13.0, 9.0, 6.0]:
			draw_line(Vector2(8, y), Vector2(x, y), Color(color, 0.08 * power), w)
		draw_line(Vector2(8, y), Vector2(x, y), color, 2.5)
		var knob := Rect2(x - 8, y - 11, 16, 22)
		draw_rect(knob.grow(1), Color(0, 0, 0, 0.7))
		Carbon.vgrad(self, knob, Color("7a8188"), Color("2a2e32"))
		draw_line(knob.position, Vector2(knob.end.x, knob.position.y), Color("aeb5bc"), 1.0)
		draw_line(Vector2(x, y - 6), Vector2(x, y + 6), Color(color, 0.3 * power), 5.0)
		draw_line(Vector2(x, y - 6), Vector2(x, y + 6), color, 2.0)
