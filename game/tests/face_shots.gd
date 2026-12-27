extends Node
## Крупные планы головы и плеч: в отсеке и при свете карточки из окна «ПЕРСОНАЖ».
## godot --path game res://tests/face_shots.tscn -- <папка> <номер вида>

const Body = preload("res://enemies/gunner_body.gd")
const Card = preload("res://ui/hero_pick.gd")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := int(args[1])
	var main: Node = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	var p: Node3D = main.get_node("Player")
	p.health = 1e9
	p.global_position = Vector3(0, 0.05, 29)
	p.reset_physics_interpolation()
	main.get_node("Hud").visible = false
	p.weapon.visible = false
	var g: Node3D = main.get_node("Director").spawn_at(Vector3(0, 0.05, 17), kind)
	g._yaw = PI
	g.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.02
	add_child(cam)
	cam.make_current()
	for i in 90:
		await get_tree().physics_frame
		g._body.pose(1.0 / 120.0, Vector3.ZERO, PI, Vector3.INF, 0.0)
	var views := [["front", Vector3(0, 0, 1), 0.80], ["quarter", Vector3(0.7, 0.05, 1), 0.80], ["profile", Vector3(1, 0, 0.04), 0.80],
		["profile_r", Vector3(-1, 0, 0.04), 0.80], ["bust", Vector3(0.3, 0.1, 1), 1.55]]
	for view: Array in views:
		var at := g.global_position + Vector3(0, 1.69 if view[2] < 1.0 else 1.50, 0)
		cam.global_position = at + (view[1] as Vector3).normalized() * float(view[2])
		cam.look_at(at)
		await shot(args[0] + "/h_" + view[0] + ".png")
	# Поворот головы к цели сбоку, вверх и вниз: пряди, коса и воротник не должны протыкать плечи.
	for turn: Array in [["turn_l", Vector3(9, 0.5, 6)], ["turn_r", Vector3(-9, 0.5, 6)], ["look_up", Vector3(0, 8, 6)], ["look_down", Vector3(0, -4, 4)]]:
		for i in 80:
			await get_tree().physics_frame
			g._body.pose(1.0 / 120.0, Vector3.ZERO, PI, g.global_position + Vector3(0, 1.6, 0) + turn[1], 0.0)
		for side: Array in [["", Vector3(0.5, 0.25, 1)], ["_rear", Vector3(-0.7, 0.4, -1)]]:
			var to := g.global_position + Vector3(0, 1.55, 0)
			cam.global_position = to + (side[1] as Vector3).normalized() * 1.3
			cam.look_at(to)
			await shot(args[0] + "/t_" + turn[0] + side[0] + ".png")
	# Свет карточки.
	var card: Control = Card.Card.new(kind)
	card.custom_minimum_size = Vector2(600, 900)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(card)
	card.wake(true)
	card.view.size = Vector2i(600, 700)
	for i in 30:
		await get_tree().physics_frame
	card.set_process(false)
	var c: Camera3D = card._rig.get_child(0)
	c.near = 0.02
	for view: Array in [["card_front", 0.0], ["card_quarter", 0.65]]:
		card._rig.rotation.y = view[1]
		c.position = Vector3(0, 1.66, 1.0)
		c.rotation = Vector3.ZERO
		c.fov = 28.0
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		card.view.get_texture().get_image().get_region(Rect2i(20, 0, 560, 700)).save_png(args[0] + "/h_" + view[0] + ".png")
	get_tree().quit()


func shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var h := img.get_height()
	img = img.get_region(Rect2i(int((img.get_width() - h * 0.8) / 2.0), 0, int(h * 0.8), h))
	img.resize(560, 700)
	img.save_png(path)
