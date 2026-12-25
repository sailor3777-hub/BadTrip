extends Node
## Снимки пистолета настоящим щелчком мыши и клавишей R.


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	var gun: Node3D = p.weapon
	await wait(0.8)
	p.global_position = Vector3(-1.75, 0.05, 12)
	p.reset_physics_interpolation()
	await wait(0.3)
	await shot(out + "/gun_idle.png")
	await mouse()
	await shot(out + "/gun_fire.png")
	print("щелчок мышью: патронов ", gun.ammo)
	for i in 6:
		await wait(0.13)
		await mouse()
	await wait(0.12)
	await shot(out + "/gun_after.png")
	var r := InputEventKey.new()
	r.physical_keycode = KEY_R
	r.pressed = true
	Input.parse_input_event(r)
	await wait(0.05)
	print("перезарядка по R: ", gun.reloading)
	for at: float in [0.14, 0.28, 0.46, 0.56, 0.66, 0.76, 0.95, 1.1, 1.25]: # кадры в точные моменты
		while gun.reloading and gun._reload_t < at:
			await get_tree().process_frame
		await shot(out + "/reload_%.2f.png" % at)
	await wait(1.0)
	print("после перезарядки: ", gun.ammo)
	# Модель сбоку, чтобы оценить форму.
	gun.set_process(false)
	gun.position = Vector3(0.0, 0.02, -0.3)
	gun.rotation = Vector3(0.0, PI / 2, 0.0)
	await wait(0.1)
	await shot(out + "/gun_side.png")
	get_tree().quit()


func mouse() -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		Input.parse_input_event(ev)
	await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
