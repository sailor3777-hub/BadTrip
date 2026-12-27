extends Node
## Снимки карты с разных точек без оружия и экрана игрока. Аргумент: папка.

const VIEWS := [
	["start", Vector3(0, 1.7, 28), Vector3(0, 2.5, 0)], ["trench", Vector3(-9, 2.5, -1), Vector3(3, -2, -10)],
	["containers", Vector3(0, 1.7, -14.5), Vector3(-9, 2, -26)], ["ramp", Vector3(8, 1.7, -4), Vector3(19, 2.5, -20)],
	["crates", Vector3(-10, 1.7, 10), Vector3(-22, 2, 14)], ["tunnel", Vector3(-9, 1.7, 25), Vector3(-15, 1, 17)],
	["wall", Vector3(20, 1.7, 22), Vector3(24, 3, 20)], ["top", Vector3(-21, 4.8, -28), Vector3(6, 2, 6)],
	["ceiling", Vector3(3, 1.7, 14), Vector3(10, 14, 2)], ["opening_below", Vector3(6, -12.3, 9), Vector3(1, -3, -9)],
	["floor", Vector3(2, 1.7, 9), Vector3(4, 0, 5.5)], ["side", Vector3(15, 1.7, 17), Vector3(20, 1.5, 6)],
	["corridor_left", Vector3(-23.3, 4.7, -38.5), Vector3(0, 4.3, -37)], ["corridor_right", Vector3(23.3, 4.7, -38.5), Vector3(0, 4, -37)],
	["window_from_corridor", Vector3(-9.5, 4.7, -35), Vector3(-3, 2.5, -16)], ["windows_from_floor", Vector3(0, 1.7, -8), Vector3(0, 4.5, -33)],
	["windows_from_platform", Vector3(-15, 4.7, -19), Vector3(-4, 4.6, -33)], ["gate_orange", Vector3(-17, 4.7, -23), Vector3(-19.3, 3.8, -33)],
	["gate_teal", Vector3(17, 5.7, -23), Vector3(19.3, 4.8, -33)], ["gate_inside", Vector3(10.5, 4.7, -39), Vector3(18.5, 4.6, -33)],
	["ramp_from_top", Vector3(15.5, 1.7, -8.5), Vector3(-4, -6, -8.5)], ["ramp_from_bottom", Vector3(-22.5, -12.3, -5), Vector3(0, -7, -9)],
	["lower_corner_south", Vector3(22, -7, 30), Vector3(-14, -12, -8)], ["lower_corner_north", Vector3(22, -8, -30), Vector3(-18, -11, 16)],
	["dock_facing_ramp", Vector3(-7, -7, -8.5), Vector3(-24, -11, -8.5)], ["dock_close", Vector3(-13, -12.3, 9), Vector3(-24, -10, 7)],
	["docks_row", Vector3(-10, -11, 29), Vector3(-24, -11, -6)],
	# Пятое число: где стоит боец, перед которым ворота открыты.
	["gate_orange_open", Vector3(-17, 4.7, -23), Vector3(-19.3, 3.8, -33), Vector3(-19, 3, -29)],
	["gate_teal_open", Vector3(19, 5.7, -26), Vector3(19, 4.8, -36), Vector3(19, 4, -29)],
]


## Стоит у ворот вместо бойца.
class Stand extends CharacterBody3D:
	var dead := false


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	add_child(preload("res://world/test_room.gd").new())
	var cam := Camera3D.new()
	cam.fov = 75.0
	add_child(cam)
	cam.make_current()
	var stand := Stand.new()
	add_child(stand)
	for v: Array in VIEWS:
		cam.look_at_from_position(v[1], v[2])
		if v.size() > 3:
			stand.add_to_group("fighters")
			stand.position = v[3]
			await get_tree().create_timer(0.6).timeout
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + v[0] + ".png")
	get_tree().quit()
