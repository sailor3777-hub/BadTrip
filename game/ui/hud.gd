extends CanvasLayer
## Прицел и спидометр.

const Carbon = preload("res://ui/carbon.gd")

const Synth = preload("res://core/synth.gd")

var _speedo: Speedo
var _health: Health
var _blood: ColorRect
var _pain := 0.0
var _title: Label
var _ammo: Ammo
var _rack: Rack
var _scope: ColorRect


func _ready() -> void:
	_make_scope()
	_make_blood()
	var cross := Crosshair.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cross)
	var player := get_node("../Player")
	player.weapon.target_hit.connect(cross.mark)
	player.weapon.scoped.connect(func(on: bool) -> void:
		_scope.visible = on and not player.weapon.spec.get("red_dot", false) # у коллиматора своё стекло
		cross.queue_redraw())
	player.weapon.switched.connect(func(_i: int) -> void: cross.queue_redraw())
	var ouch := _sound(Synth.sweep(170.0, 60.0, 0.22, 0.45, 12.0, 0.9))
	var good := _sound(Synth.sweep(420.0, 1050.0, 0.28, 0.0, 6.0, 0.5))
	player.hurt.connect(func(amount: float, from: Vector3) -> void:
		_pain = minf(_pain + amount * 0.03, 1.0)
		cross.point_at(from)
		ouch.play())
	player.healed.connect(good.play)

	_health = Health.new()
	_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health.anchor_top = 1.0
	_health.anchor_bottom = 1.0
	_health.offset_left = 32
	_health.offset_right = 302
	_health.offset_top = -138
	_health.offset_bottom = -26
	add_child(_health)

	_title = Label.new()
	_title.text = "ТЕБЯ УБИЛИ"
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.offset_bottom = -260
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", Carbon.label_font())
	_title.add_theme_font_size_override("font_size", 72)
	_title.add_theme_color_override("font_color", Carbon.LED_RED)
	add_child(_title)

	_speedo = Speedo.new()
	_speedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speedo.anchor_left = 0.5
	_speedo.anchor_right = 0.5
	_speedo.anchor_top = 1.0
	_speedo.anchor_bottom = 1.0
	_speedo.offset_left = -190
	_speedo.offset_right = 190
	_speedo.offset_top = -138
	_speedo.offset_bottom = -26
	add_child(_speedo)

	_ammo = Ammo.new()
	_ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo.anchor_left = 1.0
	_ammo.anchor_right = 1.0
	_ammo.anchor_top = 1.0
	_ammo.anchor_bottom = 1.0
	_ammo.offset_left = -302
	_ammo.offset_right = -32
	_ammo.offset_top = -138
	_ammo.offset_bottom = -26
	add_child(_ammo)

	_rack = Rack.new()
	_rack.gun = player.weapon
	_rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rack.anchor_left = 1.0
	_rack.anchor_right = 1.0
	_rack.anchor_top = 1.0
	_rack.anchor_bottom = 1.0
	_rack.offset_left = -302
	_rack.offset_right = -32
	_rack.offset_top = -434
	_rack.offset_bottom = -150
	add_child(_rack)
	player.weapon.switched.connect(_rack.pop)


func set_death_text(text: String) -> void:
	_title.text = text


func _sound(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -5.0
	add_child(p)
	return p


## Вид в снайперский прицел: круг, тонкий крест и красная точка.
func _make_scope() -> void:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec2 size = vec2(1920.0, 1080.0);
float line(float d, float w) { return 1.0 - smoothstep(w, w + 1.2, abs(d)); }
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = length(p);
	float big = size.y * 0.47;
	float near = size.y * 0.13;
	// Тонкие линии у центра, толстые к краю.
	float cross_line = max(line(p.x, r > near ? 2.6 : 0.6), line(p.y, r > near ? 2.6 : 0.6)) * step(7.0, r);
	float step_px = size.y * 0.026;
	float tick = 0.0;
	if (r < near) {
		tick = max(line(mod(p.x + step_px * 0.5, step_px) - step_px * 0.5, 0.6) * step(abs(p.y), 5.0),
			line(mod(p.y + step_px * 0.5, step_px) - step_px * 0.5, 0.6) * step(abs(p.x), 5.0));
	}
	float ink = max(cross_line, tick * step(7.0, r));
	vec3 col = mix(vec3(0.0), vec3(0.10, 0.94, 0.85) * 0.75, ink);
	float shade = smoothstep(big * 0.72, big, r) * 0.85;
	float a = max(ink * 0.85, shade);
	float dot_red = 1.0 - smoothstep(2.0, 3.2, r);
	col = mix(col, vec3(1.0, 0.12, 0.12), dot_red);
	a = max(a, dot_red);
	float outside = smoothstep(big - 1.0, big + 1.0, r);
	float rim = exp(-pow((r - big) / 3.0, 2.0)); // фиолетовый блик по краю линзы
	col = mix(col, vec3(0.0), outside) + vec3(0.45, 0.15, 1.0) * rim * 0.55;
	COLOR = vec4(col, max(a, outside));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_scope = ColorRect.new()
	_scope.material = mat
	_scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope.visible = false
	_scope.resized.connect(func() -> void: mat.set_shader_parameter("size", _scope.size))
	add_child(_scope)


## Красные края экрана при ранении.
func _make_blood() -> void:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float power = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.45, 1.5, length(p));
	COLOR = vec4(0.85, 0.02, 0.03, edge * power);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_blood = ColorRect.new()
	_blood.material = mat
	_blood.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blood)


func _process(delta: float) -> void:
	var player := get_node("../Player")
	_health.show_value(player.health)
	_title.visible = player.dead
	_pain = maxf(_pain - delta * 1.6, 0.0)
	var low := clampf(1.0 - player.health / 35.0, 0.0, 1.0) * (0.35 + 0.12 * sin(Time.get_ticks_msec() * 0.006))
	_blood.material.set_shader_parameter("power", 1.0 if player.dead else maxf(_pain, low))
	_speedo.show_values(player.horizontal_speed(), player.peak_speed)
	_ammo.show_values(player.weapon.ammo, player.weapon.mag_size, player.weapon.reloading, player.weapon.spec.name)


class Crosshair extends Control:
	const MARK_COLORS := {"hit": Color.WHITE, "head": Color("ffb020"), "kill": Color("ff2a2a")}
	var _mark := 0.0
	var _arrows: Array[Dictionary] = [] # откуда прилетело
	var _kind := "hit"

	func mark(kind: String) -> void:
		_kind = kind
		_mark = 1.0
		queue_redraw()

	func point_at(from: Vector3) -> void:
		_arrows.append({"from": from, "left": 1.0})
		if _arrows.size() > 4:
			_arrows.pop_front()

	func _process(delta: float) -> void:
		if not _arrows.is_empty():
			for a in _arrows:
				a.left -= delta * 1.1
			_arrows = _arrows.filter(func(a: Dictionary) -> bool: return a.left > 0.0)
			queue_redraw()
		if _mark > 0.0:
			_mark = maxf(_mark - delta * (2.5 if _kind == "kill" else 5.0), 0.0)
			queue_redraw()

	func _draw() -> void:
		var player := get_node("../../Player")
		for a in _arrows:
			var to: Vector3 = a.from - player.global_position
			var side := Basis(Vector3.UP, -player.yaw) * to
			var angle := atan2(side.z, side.x)
			draw_arc(Vector2.ZERO, 92.0, angle - 0.28, angle + 0.28, 20, Color(1.0, 0.12, 0.1, minf(a.left * 1.5, 0.9)), 7.0, true)
		if _mark > 0.0:
			var near := 9.0 + 7.0 * _mark
			var far := near + (15.0 if _kind == "kill" else 10.0)
			var c := Color(MARK_COLORS[_kind], minf(_mark * 2.0, 1.0))
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var n := d.normalized()
				draw_line(n * (near - 1.0), n * (far + 1.0), Color(0, 0, 0, c.a * 0.7), 5.0, true)
				draw_line(n * near, n * far, c, 3.0, true)
		if player.weapon.in_scope or player.weapon._want == 7: # в прицеле своя марка, у снайперки без прицела креста нет
			return
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(d * 5, d * 13, Color(0, 0, 0, 0.7), 4.0)
			draw_line(d * 6, d * 12, Color("19f0d8"), 2.0)
		draw_circle(Vector2.ZERO, 1.5, Color.WHITE)


class Health extends "res://ui/carbon.gd".Plate:
	var _value := -1.0

	func show_value(v: float) -> void:
		if v != _value:
			_value = v
			queue_redraw()

	func _draw() -> void:
		super._draw()
		var scr := Rect2(28, 14, size.x - 56, size.y - 28)
		Carbon.screen(self, scr)
		var color: Color = Carbon.SCREEN_TEXT
		if _value <= 25.0:
			color = Carbon.LED_RED
		elif _value <= 50.0:
			color = Carbon.WARN
		var f := Carbon.digit_font()
		draw_string(f, Vector2(scr.position.x + 12, 60), "%3d" % ceili(_value), HORIZONTAL_ALIGNMENT_LEFT, -1, 44, color)
		draw_string(f, Vector2(scr.position.x, 34), "ЗДОРОВЬЕ", HORIZONTAL_ALIGNMENT_RIGHT, scr.size.x - 12, 16, Carbon.SCREEN_DIM)
		var bar := Rect2(scr.position.x + 12, 74, scr.size.x - 24, 12)
		draw_rect(bar, Color("123124"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * _value / 100.0, bar.size.y)), color)


class Ammo extends "res://ui/carbon.gd".Plate:
	var _left := -1
	var _size := 1
	var _busy := false
	var _name := ""

	func show_values(left: int, mag: int, busy: bool, title: String) -> void:
		if left != _left or busy != _busy or title != _name:
			_name = title
			_left = left
			_size = mag
			_busy = busy
			queue_redraw()

	func _draw() -> void:
		super._draw()
		var scr := Rect2(28, 14, size.x - 56, size.y - 28)
		Carbon.screen(self, scr)
		var color: Color = Carbon.SCREEN_TEXT
		if _left == 0:
			color = Carbon.LED_RED
		elif _left <= mini(5, _size / 3):
			color = Carbon.WARN
		var f := Carbon.digit_font()
		draw_string(f, Vector2(scr.position.x + 12, 60), "%2d" % _left, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, color)
		draw_string(f, Vector2(scr.position.x + 72, 60), "/ %d" % _size, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Carbon.SCREEN_DIM)
		var note := "ЗАРЯЖАЮ" if _busy else _name
		draw_string(f, Vector2(scr.position.x, 34), note, HORIZONTAL_ALIGNMENT_RIGHT, scr.size.x - 12, 16, Carbon.WARN if _busy else Carbon.SCREEN_DIM)
		var step := (scr.size.x - 24) / _size
		for i in _size:
			draw_rect(Rect2(scr.position.x + 12 + i * step, 74, step - 3, 12), color if i < _left else Color("123124"))


## Список оружия с номерами клавиш: появляется при смене и гаснет.
class Rack extends "res://ui/carbon.gd".Plate:
	const Arsenal = preload("res://weapons/arsenal.gd")
	var gun: Node3D
	var _left := 0.0
	var _index := 0

	func _ready() -> void:
		modulate.a = 0.0

	func pop(index: int) -> void:
		_index = index
		_left = 1.6
		queue_redraw()

	func _process(delta: float) -> void:
		_left = maxf(_left - delta, 0.0)
		modulate.a = minf(_left * 3.0, 1.0)

	func _draw() -> void:
		super._draw()
		var scr := Rect2(28, 14, size.x - 56, size.y - 28)
		Carbon.screen(self, scr)
		var f := Carbon.digit_font()
		var row := scr.size.y / Arsenal.LIST.size()
		for i in Arsenal.LIST.size():
			var y := scr.position.y + row * i
			var on := i == _index
			if on:
				draw_rect(Rect2(scr.position.x + 4, y + 3, scr.size.x - 8, row - 6), Color("123124"))
				draw_rect(Rect2(scr.position.x + 4, y + 3, 4, row - 6), Carbon.LED)
			var c: Color = Carbon.SCREEN_TEXT if on else Carbon.SCREEN_DIM
			if gun.allowed >> i & 1 == 0:
				c = Color(Carbon.SCREEN_DIM, 0.25) # сервер не разрешил
			draw_string(f, Vector2(scr.position.x + 18, y + row * 0.5 + 7), "%d  %s" % [i + 1, Arsenal.LIST[i].name], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)


class Speedo extends "res://ui/carbon.gd".Plate:
	var _speed := 0.0
	var _peak := 0.0

	func show_values(speed: float, peak: float) -> void:
		speed = snappedf(speed, 0.1)
		peak = snappedf(peak, 0.1)
		if speed != _speed or peak != _peak:
			_speed = speed
			_peak = peak
			queue_redraw()

	func _draw() -> void:
		super._draw()
		var scr := Rect2(28, 14, size.x - 56, size.y - 28)
		Carbon.screen(self, scr)
		var run: float = Tuning.values.speed
		# Быстрее обычного бега: распрыжка работает, цифры становятся янтарными.
		var color: Color = Carbon.WARN if _speed > run * 1.03 else Carbon.SCREEN_TEXT
		var f := Carbon.digit_font()
		draw_string(f, Vector2(scr.position.x + 10, 60), "%5.1f" % _speed, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, color)
		draw_string(f, Vector2(scr.position.x + 138, 60), "м/с", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Carbon.SCREEN_DIM)
		draw_string(f, Vector2(scr.position.x + 204, 36), "РЕКОРД", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Carbon.SCREEN_DIM)
		draw_string(f, Vector2(scr.position.x + 204, 62), "%5.1f" % _peak, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Carbon.SCREEN_TEXT)
		var bar := Rect2(scr.position.x + 12, 76, scr.size.x - 24, 8)
		draw_rect(bar, Color("123124"))
		var full := run * 2.5
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(_speed / full, 1.0), bar.size.y)), color)
		var mark := bar.position.x + bar.size.x * run / full
		draw_line(Vector2(mark, bar.position.y - 3), Vector2(mark, bar.end.y + 3), Carbon.LED, 2.0)
