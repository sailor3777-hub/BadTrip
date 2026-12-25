extends Node
## Снимки каждого ствола в игре: покой, выстрел, перезарядка пустого.


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	var gun: Node3D = p.weapon
	await get_tree().create_timer(0.8).timeout
	p.global_position = Vector3(-1.75, 0.05, 12)
	p.reset_physics_interpolation()
	for i in range(1, gun.Arsenal.LIST.size()):
		var id: String = gun.Arsenal.LIST[i].id
		var key := InputEventKey.new()
		key.physical_keycode = (KEY_1 + i) as Key
		key.pressed = true
		Input.parse_input_event(key)
		await get_tree().create_timer(0.6).timeout
		await shot("%s/%d_%s_0.png" % [out, i, id])
		gun.pull_trigger()
		await get_tree().process_frame
		await shot("%s/%d_%s_1.png" % [out, i, id])
		await get_tree().create_timer(0.3).timeout
		gun.ammo = 0
		gun._slide_locked = gun.spec.holds_open
		gun.start_reload()
		var k := 2
		for at: float in [0.64, 0.8, 1.08]:
			while gun.reloading and gun._phase() < at:
				await get_tree().process_frame
			await shot("%s/%d_%s_%d.png" % [out, i, id, k])
			k += 1
		while gun.reloading:
			await get_tree().process_frame
	get_tree().quit()


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	img.save_png(path)
