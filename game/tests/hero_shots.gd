extends Node
## Выбор персонажа настоящими щелчками: меню > ПЕРСОНАЖ > каждый боец > ГОТОВО или Esc > перезагрузка меню.
## Снимки в папку из аргумента. net.cfg возвращается как был.

const Rules = preload("res://core/rules.gd")
const Body = preload("res://enemies/gunner_body.gd")
var out := ""
var ok := true


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null # пережить смену сцен
	await frames(3)
	var had := FileAccess.file_exists("res://net.cfg")
	var old := FileAccess.get_file_as_bytes("res://net.cfg") if had else PackedByteArray()
	var t := Time.get_ticks_msec()
	var m := await menu()
	print("меню открылось за %d мс" % (Time.get_ticks_msec() - t))
	var who := [Rules.nick, Rules.address]
	await frames(60)
	await shot("hero_menu")
	check("до первого показа модели не собраны", m._heroes.cards.all(func(c: Control) -> bool: return c.body == null))
	# Начинаем со второго: иначе первый щелчок мог бы попасть в уже выбранного.
	for i in Body.LOOKS.size():
		var kind := (Rules.hero + 1) % Body.LOOKS.size()
		var id: String = Body.Kind.keys()[kind].to_lower()
		t = Time.get_ticks_usec()
		await press(m._buttons["ПЕРСОНАЖ"], Vector2.INF, 1)
		print("окно открылось за %d мс" % ((Time.get_ticks_usec() - t) / 1000))
		check("окно открыто, модели рисуются", m._hero.visible and not m._home.visible and drawn(m) == Body.LOOKS.size())
		var frame: Rect2 = m._hero.get_global_rect()
		check("окно на экране: %s" % frame, get_viewport().get_visible_rect().encloses(frame) and frame.position.y > 260.0)
		var card: Control = m._heroes.cards[kind]
		# Щёлкаем в разные места: по модели, по имени, по описанию.
		await press(card, card.size * [Vector2(0.5, 0.4), Vector2(0.3, 0.79), Vector2(0.9, 0.97)][i % 3])
		check("%s выбран" % id, Rules.hero == kind and card.chosen and m._heroes.cards.filter(func(c: Control) -> bool: return c.chosen).size() == 1)
		check("боец на фоне сразу он", m._body.kind == kind)
		await frames(100)
		await shot("hero_pick_" + id)
		if i % 2 == 0:
			await press(m._buttons["ГОТОВО"])
		else:
			await escape()
		check("вернулись на главную, модели стоят", m._home.visible and not m._hero.visible and drawn(m) == 0 and not m._heroes.cards[0].can_process())
		await frames(60)
		await shot("hero_menu_" + id)
		Rules.hero = 0 if kind else 1 # память портим: вернуть выбор может только файл
		m = await menu()
		check("%s пережил перезагрузку меню" % id, Rules.hero == kind and m._body.kind == kind and m._heroes.cards[kind].chosen)
		check("имя и адрес целы", [Rules.nick, Rules.address] == who)
	if had:
		FileAccess.open("res://net.cfg", FileAccess.WRITE).store_buffer(old)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("res://net.cfg"))
	print("PASS hero_shots" if ok else "FAIL hero_shots")
	get_tree().quit(0 if ok else 1)


## Главное меню заново.
func menu() -> Node:
	var was := get_tree().current_scene
	get_tree().change_scene_to_file(Rules.START_MENU)
	while get_tree().current_scene == null or get_tree().current_scene == was:
		await get_tree().process_frame
	await frames(5)
	return get_tree().current_scene


func drawn(m: Node) -> int:
	return m._heroes.cards.filter(func(c: Control) -> bool: return c.view.render_target_update_mode != SubViewport.UPDATE_DISABLED).size()


func escape() -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = down
		Input.parse_input_event(ev)
	await frames(5)


func press(c: Control, at := Vector2.INF, wait := 5) -> void:
	if at == Vector2.INF:
		at = c.size * 0.5
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = get_viewport().get_screen_transform() * (c.get_global_transform_with_canvas() * at)
		ev.global_position = ev.position
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	await frames(wait)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")


func check(what: String, good: bool) -> void:
	print("  %s %s" % ["ok  " if good else "FAIL", what])
	ok = ok and good
