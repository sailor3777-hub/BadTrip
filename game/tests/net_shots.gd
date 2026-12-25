extends Node
## Путь игрока в сеть настоящими кнопками: меню > имя и адрес > В СЕТЬ > матч > меню паузы > выход. Снимки в папку.
## Сервер уже должен работать: godot --path game res://tests/net_shots.tscn -- <папка> <адрес>. Свой net.cfg возвращается как был.

const Rules = preload("res://core/rules.gd")
var out := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null
	await frames(3)
	var had := FileAccess.file_exists("res://net.cfg")
	var old := FileAccess.get_file_as_string("res://net.cfg") if had else ""
	var speed: float = Tuning.values.speed
	get_tree().change_scene_to_file(Rules.START_MENU)
	await frames(60)
	await shot("net_menu1")
	var m: Node = get_tree().current_scene
	await press(m._buttons["ПОДКЛЮЧИТЬСЯ К СЕРВЕРУ"])
	m._address.edit.text = "127.0.0.1:1"
	await press(m._buttons["В СЕТЬ"])
	var t := Time.get_ticks_msec()
	while m._link and Time.get_ticks_msec() - t < 12000:
		await get_tree().process_frame
	print("нет сервера: ", m._status.text)
	await shot("net_menu2")
	m._nick.edit.text = "КАПИТАН"
	m._address.edit.text = a[1]
	await press(m._buttons["В СЕТЬ"])
	t = Time.get_ticks_msec()
	while (get_tree().current_scene == null or get_tree().current_scene.name != "Main") and Time.get_ticks_msec() - t < 15000:
		await get_tree().process_frame
	print("вошли за %d мс" % (Time.get_ticks_msec() - t))
	await frames(200)
	var main: Node = get_tree().current_scene
	var net: Node = main.get_node("Online")
	print("бойцов: ", main.get_node("Deathmatch").fighters.size(), ", кукол: ", net._puppets.size())
	await shot("net_game")
	var cam := Camera3D.new()
	cam.fov = 50.0
	main.add_child(cam)
	for id: int in net._puppets:
		var pup: Variant = net._puppets[id]
		if is_instance_valid(pup) and pup.alive and pup.human:
			cam.make_current()
			var face := Basis(Vector3.UP, pup._row.yaw) * Vector3(0.6, 0, -1)
			cam.look_at_from_position(pup.global_position + face * 2.6 + Vector3.UP * 1.3, pup.global_position + Vector3.UP * 0.8)
			await frames(3)
			await shot("net_human")
	main.get_node("Player").camera.make_current()
	main.get_node("Menu").set_open(true)
	await frames(5)
	print("пауза в сети: ", get_tree().paused)
	await shot("net_pause")
	main.get_node("Menu").set_open(false)
	main.get_node("MatchHud")._leave(Rules.START_MENU)
	await frames(60)
	print("вернулись в: ", get_tree().current_scene.name, ", связь закрыта: ", Rules.online == null, ", настройки свои: ", Tuning.values.speed == speed and Tuning._own.is_empty())
	if had:
		FileAccess.open("res://net.cfg", FileAccess.WRITE).store_string(old)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("res://net.cfg"))
	get_tree().quit()


func press(c: Control) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = get_viewport().get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
		ev.global_position = ev.position
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	await frames(5)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + id + ".png")
