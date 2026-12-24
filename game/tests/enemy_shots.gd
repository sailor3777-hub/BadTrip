extends Node
## Снимки боя с врагом, которого выпустила сама игра: подход, попадания, смерть, гибель игрока.


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	Tuning.values.enemies = 1.0
	Tuning.values.pistol_spread = 0.0
	var p: CharacterBody3D = main.get_node("Player")
	var director: Node3D = main.get_node("Director")
	p.health = 1e9
	while director.living().is_empty():
		await get_tree().process_frame
	var g: Node3D = director.living()[0]
	g.health = 100.0
	g.alert()
	# Ждём, пока сам дойдёт и встанет на виду.
	var waited := 0.0
	while waited < 20.0 and not (g.sees and g.global_position.distance_to(p.global_position) < 15.0):
		await wait(0.1)
		waited += 0.1
	print("дошёл сам за %.1f с, до игрока %.1f м" % [waited, g.global_position.distance_to(p.global_position)])
	for i in 3:
		await wait(0.5)
		aim(p, g.parts["shin_l" if i < 2 else "chest"].global_position)
		await get_tree().process_frame
		p.weapon.pull_trigger()
		await wait(0.2)
		aim(p, g.parts.chest.global_position)
		await shot(out + "/f%d.png" % i)
	print("здоровье врага ", g.health)
	p.health = 100.0
	aim(p, g.parts.head.global_position)
	await get_tree().process_frame
	p.weapon.pull_trigger()
	await wait(0.4)
	await shot(out + "/f3.png")
	p.take_damage(55.0, p.global_position + Vector3(3, 1, 0))
	await wait(0.1)
	await shot(out + "/f4.png")
	p.take_damage(500.0, p.global_position + Vector3(3, 1, 0))
	await wait(0.8)
	await shot(out + "/f5.png")
	get_tree().quit()


func aim(p: Node3D, at: Vector3) -> void:
	var to: Vector3 = at - p.head_point()
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
