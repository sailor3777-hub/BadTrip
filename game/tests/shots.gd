extends Node
## Снимки игры в папку, переданную аргументом, плюс проверка меню настоящими событиями мыши.


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	var menu: CanvasLayer = main.get_node("Menu")
	await frames(60)
	await shot(out + "/start.png")
	p.global_position = Vector3(-19, 3.05, -20)
	p.yaw = -2.2
	p.pitch = -0.25
	p.reset_physics_interpolation()
	await frames(20)
	await shot(out + "/platform.png")
	p.respawn()

	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(10)
	await shot(out + "/menu.png")
	menu._sliders.max_fps._start_typing()
	await frames(5)
	await shot(out + "/typing.png")
	menu._sliders.max_fps._edit.text = ""
	menu._sliders.max_fps.drag_ended.disconnect(Tuning.save)
	menu._sliders.max_fps._edit.release_focus()
	# Без сохранения: пользовательский файл настроек не трогаем.
	var s: Control = menu._sliders.speed
	s.drag_ended.disconnect(Tuning.save)
	var before: float = Tuning.values.speed
	click(s, Vector2(s.size.x * 0.8, 41), true)
	await frames(5)
	await shot(out + "/drag.png")
	click(s, Vector2(s.size.x * 0.8, 41), false)
	await frames(3)
	print("ползунок скорости: %.1f -> %.1f" % [before, Tuning.values.speed])
	print("мышь свободна: ", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var play: Control = menu._play
	click(play, play.size * 0.5, true)
	click(play, play.size * 0.5, false)
	await frames(5)
	print("меню закрыто кнопкой: ", not menu._plate.visible)
	print("вертикальная синхронизация: ", DisplayServer.window_get_vsync_mode(), ", предел FPS: ", Engine.max_fps)
	p.global_position = Vector3(-1.75, 0.05, 8.3)
	p.reset_physics_interpolation()
	Input.action_press("lean_right")
	await frames(90)
	await shot(out + "/lean.png")
	Input.action_release("lean_right")
	Input.action_press("crouch")
	p.global_position = Vector3(-13.5, 0.05, 22.5)
	p.reset_physics_interpolation()
	await frames(90)
	await shot(out + "/crouch.png")
	get_tree().quit()


func click(target: Control, at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = get_viewport().get_screen_transform() * (target.get_global_transform_with_canvas() * at)
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
