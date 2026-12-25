extends CanvasLayer
## Счёт матча: время сверху, лента убийств справа, таблица по TAB и в конце матча.

const Carbon = preload("res://ui/carbon.gd")
const Rules = preload("res://core/rules.gd")
const Deathmatch = preload("res://core/deathmatch.gd")

var _clock: Clock
var _feed: Feed
var _table: Table
var _again: Carbon.LedButton
var _exit: Carbon.LedButton
var _ping: Label

@onready var _match: Deathmatch = get_node("../Deathmatch")


func _ready() -> void:
	if not Rules.deathmatch:
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_clock = Clock.new()
	_clock.rules = _match
	_place(_clock, 0.5, 0.0, Rect2(-210, 18, 420, 96))
	_feed = Feed.new()
	_place(_feed, 1.0, 0.0, Rect2(-452, 24, 420, 200))
	_table = Table.new()
	_table.rules = _match
	var h := 128.0 + 34.0 * _match.fighters.size()
	_place(_table, 0.5, 0.5, Rect2(-330, -h * 0.5 - 60, 660, h))
	_table.visible = false
	_again = _button("ЕЩЁ РАЗ", 32.0, func() -> void: _leave(Rules.GAME))
	_exit = _button("ГЛАВНОЕ МЕНЮ", 337.0, func() -> void: _leave(Rules.START_MENU))
	if Rules.online:
		_ping = _make_ping()
	_match.scored.connect(_on_scored)
	_match.finished.connect(_on_finished)


## Сетевая игра: состав или счёт сменились.
func refresh() -> void:
	if _table == null:
		return
	_table.offset_bottom = _table.offset_top + 128.0 + 34.0 * _match.fighters.size()
	_table.queue_redraw()
	_clock.queue_redraw()


## Сетевая игра: начался новый матч.
func resume() -> void:
	_table.heading = "DEATHMATCH"
	_table.heading_color = Carbon.ENGRAVE
	_table.note = ""
	_table.visible = false
	refresh()


func _make_ping() -> Label:
	var l := Label.new()
	l.position = Vector2(32, 24)
	l.add_theme_font_override("font", Carbon.digit_font())
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Carbon.SCREEN_TEXT)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	get_node("../Online").ping_changed.connect(func(ms: int) -> void: l.text = "ПИНГ %d МС" % ms)
	return l


func _process(_delta: float) -> void:
	if _match.over and Rules.online:
		var note := "НОВЫЙ МАТЧ ЧЕРЕЗ %d" % ceili(get_node("../Online").pause_left)
		if note != _table.note:
			_table.note = note
			_table.queue_redraw()
	if not _match.over:
		_table.visible = Input.is_physical_key_pressed(KEY_TAB) and not get_tree().paused


func _on_scored(killer: Deathmatch.Fighter, victim: Deathmatch.Fighter) -> void:
	_feed.add(killer, victim)
	_clock.queue_redraw()
	_table.queue_redraw()
	if victim == _match.fighters[0]:
		get_node("../Hud").set_death_text("ТЕБЯ УБИЛ " + killer.name if killer else "ТЫ ПОГИБ")


func _on_finished() -> void:
	if not Rules.online:
		get_tree().paused = true
		get_node("../Menu").lock()
	_table.heading = ["ПОРАЖЕНИЕ", "НИЧЬЯ", "ПОБЕДА"][_match.result() + 1]
	_table.heading_color = [Carbon.LED_RED, Carbon.WARN, Carbon.LED][_match.result() + 1]
	_table.visible = true
	if Rules.online: # сервер сам начнёт следующий матч
		refresh()
		return
	_table.offset_bottom += 66
	_again.visible = true
	_exit.visible = true
	_table.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _leave(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)


func _place(c: Control, ax: float, ay: float, r: Rect2) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = r.position.x
	c.offset_right = r.end.x
	c.offset_top = r.position.y
	c.offset_bottom = r.end.y
	add_child(c)


func _button(caption: String, x: float, action: Callable) -> Carbon.LedButton:
	var b := Carbon.LedButton.new(caption)
	b.visible = false
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = x
	b.offset_right = x + 291
	b.offset_top = -76
	b.offset_bottom = -32
	b.pressed.connect(action)
	_table.add_child(b)
	return b


class Clock extends "res://ui/carbon.gd".Plate:
	var rules: Node
	var _shown := -1

	func _process(_delta: float) -> void:
		var s := ceili(rules.left)
		if s != _shown:
			_shown = s
			queue_redraw()

	func _draw() -> void:
		super._draw()
		var scr := Rect2(28, 12, size.x - 56, size.y - 24)
		Carbon.screen(self, scr)
		var f := Carbon.digit_font()
		var s := maxi(_shown, 0)
		@warning_ignore("integer_division")
		var time := "%d:%02d" % [s / 60, s % 60]
		draw_string(f, Vector2(scr.position.x, 50), time, HORIZONTAL_ALIGNMENT_CENTER, scr.size.x, 34, Carbon.LED_RED if s <= 30 else Carbon.SCREEN_TEXT)
		draw_string(f, Vector2(scr.position.x, 74), "до %d" % Rules.frags, HORIZONTAL_ALIGNMENT_CENTER, scr.size.x, 16, Carbon.SCREEN_DIM)
		var rival: RefCounted = null # лучший из остальных
		for one: RefCounted in rules.table():
			if one != rules.fighters[0]:
				rival = one
				break
		_side(scr.position.x + 12, rules.fighters[0], HORIZONTAL_ALIGNMENT_LEFT)
		if rival:
			_side(scr.end.x - 122, rival, HORIZONTAL_ALIGNMENT_RIGHT)

	func _side(x: float, who: RefCounted, align: HorizontalAlignment) -> void:
		draw_string(Carbon.digit_font(), Vector2(x, 54), str(who.kills), align, 110, 40, who.color.lightened(0.25))
		draw_string(Carbon.label_font(), Vector2(x, 75), who.name, align, 110, 16, who.color.lightened(0.25))


class Feed extends Control:
	const Carbon = preload("res://ui/carbon.gd")
	var _lines: Array[Dictionary] = []

	func add(killer: RefCounted, victim: RefCounted) -> void:
		_lines.append({killer = killer, victim = victim, time = 5.0})
		if _lines.size() > 5:
			_lines.pop_front()
		queue_redraw()

	func _process(delta: float) -> void:
		if _lines.is_empty() or get_tree().paused:
			return
		for l in _lines:
			l.time -= delta
		_lines = _lines.filter(func(l: Dictionary) -> bool: return l.time > 0.0)
		queue_redraw()

	func _draw() -> void:
		var f := Carbon.label_font()
		for i in _lines.size():
			var l := _lines[i]
			var a := minf(l.time * 2.0, 1.0)
			var words: Array = [[l.victim.name, l.victim.color.lightened(0.25)]]
			if l.killer:
				words = [[l.killer.name, l.killer.color.lightened(0.25)], ["убил", Carbon.ENGRAVE]] + words
				if l.victim.name == "ТЫ":
					words[-1][0] = "ТЕБЯ"
			var w := 0.0
			for word: Array in words:
				w += f.get_string_size(word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 10.0
			var x := size.x - w - 4.0
			draw_rect(Rect2(x - 12, i * 34, w + 16, 28), Color(0.02, 0.03, 0.03, 0.7 * a))
			for word: Array in words:
				draw_string(f, Vector2(x, i * 34 + 20), word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(word[1], a))
				x += f.get_string_size(word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 10.0


class Table extends "res://ui/carbon.gd".Plate:
	var rules: Node
	var heading := "DEATHMATCH"
	var note := ""
	var heading_color := Carbon.ENGRAVE

	func _draw() -> void:
		super._draw()
		if heading_color == Carbon.ENGRAVE:
			draw_string(Carbon.label_font(), Vector2(0, 44), heading, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, heading_color)
		else:
			var w := Carbon.label_font().get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
			Carbon.glow_text(self, Vector2((size.x - w) * 0.5, 48), heading, 36, heading_color, 1.5)
		if note != "":
			draw_string(Carbon.label_font(), Vector2(0, size.y + 34), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Carbon.LED)
		var list: Array = rules.table()
		var scr := Rect2(32, 64, size.x - 64, 34.0 * list.size() + 38)
		Carbon.screen(self, scr)
		var f := Carbon.digit_font()
		draw_string(f, Vector2(scr.end.x - 250, 86), "УБИЙСТВ", HORIZONTAL_ALIGNMENT_RIGHT, 110, 16, Carbon.SCREEN_DIM)
		draw_string(f, Vector2(scr.end.x - 124, 86), "СМЕРТЕЙ", HORIZONTAL_ALIGNMENT_RIGHT, 110, 16, Carbon.SCREEN_DIM)
		for i in list.size():
			var y := 96.0 + 34.0 * i
			var one: RefCounted = list[i]
			if one == rules.fighters[0]:
				draw_rect(Rect2(scr.position.x, y, scr.size.x, 32), Color(Carbon.LED, 0.13))
			var c: Color = one.color.lightened(0.25)
			draw_string(f, Vector2(scr.position.x + 14, y + 23), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Carbon.SCREEN_DIM)
			draw_circle(Vector2(scr.position.x + 54, y + 16), 5.0, c, true, -1.0, true)
			draw_string(Carbon.label_font(), Vector2(scr.position.x + 74, y + 23), one.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
			draw_string(f, Vector2(scr.end.x - 250, y + 23), str(one.kills), HORIZONTAL_ALIGNMENT_RIGHT, 110, 20, Carbon.SCREEN_TEXT)
			draw_string(f, Vector2(scr.end.x - 124, y + 23), str(one.deaths), HORIZONTAL_ALIGNMENT_RIGHT, 110, 20, Carbon.SCREEN_TEXT)
