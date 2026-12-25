extends Node
## Снимки снайперской винтовки: в руках, затвор, прицел в двух приближениях, перезарядка, вид с боков.

var out := ""


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main: Node = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	var gun: Node3D = p.weapon
	await wait(0.8)
	p.global_position = Vector3(-1.75, 0.05, 12)
	p.yaw = -0.35
	p.reset_physics_interpolation()
	gun.select(7)
	await wait(0.6)
	await shot("0_idle")
	gun.pull_trigger()
	await get_tree().process_frame
	await shot("1_fire")
	for at: float in [0.55, 0.72, 0.95]:
		while gun._since_shot < at:
			await get_tree().process_frame
		await shot("2_bolt_%.2f" % at)
	await wait(0.6)
	for i in 2:
		await click()
		await wait(0.5)
		await shot("3_scope_%d" % (i + 1))
	await click()
	await wait(0.4)
	gun.ammo = 0
	gun.start_reload()
	for at: float in [0.66, 1.1]:
		while gun.reloading and gun._phase() < at:
			await get_tree().process_frame
		await shot("4_reload_%.2f" % at)
	while gun.reloading:
		await get_tree().process_frame
	gun.set_process(false)
	for s: float in [1.0, -1.0]:
		gun.position = Vector3(-0.12 * s, 0.0, -0.75)
		gun.rotation = Vector3(0.0, PI / 2 * s, 0.0)
		await wait(0.1)
		await shot("5_side_%d" % int(s))
	get_tree().quit()


func click() -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
		ev.pressed = down
		Input.parse_input_event(ev)
	await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, title])
