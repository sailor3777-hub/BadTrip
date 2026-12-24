extends Node
## Настоящий путь игрока: главное меню > DEATHMATCH > ползунок > В БОЙ > TAB > конец > ЕЩЁ РАЗ > главное меню.
## Снимки в папку из аргумента. match.cfg возвращается как был.

const Rules = preload("res://core/rules.gd")
var out := ""


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null # пережить смену сцен
	await frames(3)
	var old := FileAccess.get_file_as_string("res://match.cfg") if FileAccess.file_exists("res://match.cfg") else ""
	get_tree().change_scene_to_file(Rules.START_MENU)
	await frames(90)
	await shot("menu1")
	var m: Node = get_tree().current_scene
	await press(m._buttons["DEATHMATCH"])
	var s: Control = m._sliders.opponents
	await press(s, Vector2(s.size.x - 11, 41))
	await frames(20)
	print("противников выбрано: ", Rules.opponents)
	await shot("menu2")
	var t := Time.get_ticks_msec()
	await press(m._buttons["В БОЙ"], Vector2.INF, 0)
	while get_tree().current_scene == null or get_tree().current_scene.name != "Main":
		await get_tree().process_frame
	print("загрузка матча: %d мс" % (Time.get_ticks_msec() - t))
	await frames(400)
	var main: Node = get_tree().current_scene
	var dm: Node = main.get_node("Deathmatch")
	print("бойцов: ", dm.fighters.size())
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	dm._on_kill(dm.fighters[0].node, dm.fighters[2])
	dm._on_kill(dm.fighters[3].node, dm.fighters[0])
	await frames(5)
	await shot("tab")
	tab = tab.duplicate()
	tab.pressed = false
	Input.parse_input_event(tab)
	await frames(5)
	await shot("game")
	main.get_node("Menu").set_open(true)
	await frames(5)
	await shot("pause")
	main.get_node("Menu").set_open(false)
	dm.fighters[0].kills = 40
	dm.left = 0.01
	await frames(10)
	await shot("end")
	await press(main.get_node("MatchHud")._again)
	await frames(60)
	print("ещё раз: новый матч ", get_tree().current_scene != main, ", счёт ", get_tree().current_scene.get_node("Deathmatch").fighters[0].kills, ", пауза ", get_tree().paused)
	get_tree().current_scene.get_node("MatchHud")._leave(Rules.START_MENU)
	await frames(60)
	print("вернулись в: ", get_tree().current_scene.name)
	if old == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path("res://match.cfg"))
	else:
		FileAccess.open("res://match.cfg", FileAccess.WRITE).store_string(old)
	get_tree().quit()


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
