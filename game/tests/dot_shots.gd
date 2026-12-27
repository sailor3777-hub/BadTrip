extends "res://tests/sniper_shots.gd"
## Снимки коллиматоров АК-47 и М-4: от бедра, в прицеле, в очереди, вид с боков и сзади.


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
	for i: int in [5, 6]:
		var id: String = gun.Arsenal.LIST[i].id
		gun.select(i)
		await wait(0.6)
		await shot(id + "_0_hip")
		await click()
		await wait(0.07)
		await shot(id + "_1_raise")
		await wait(0.4)
		await shot(id + "_2_aim")
		for n in 3:
			gun.pull_trigger()
			await wait(0.12)
		gun.pull_trigger()
		await get_tree().process_frame
		await shot(id + "_3_fire")
		await click()
		await wait(0.4)
		gun.set_process(false)
		for s: float in [1.0, -1.0]:
			gun.position = Vector3(-0.12 * s, -0.03, -0.6)
			gun.rotation = Vector3(0.0, PI / 2 * s, 0.0)
			await wait(0.1)
			await shot(id + "_4_side_%d" % int(s))
		gun.position = Vector3(0.05, -0.1, -0.32)
		gun.rotation = Vector3(0.35, 0.6, 0.0)
		await wait(0.1)
		await shot(id + "_5_back")
		gun.set_process(true)
	get_tree().quit()
