extends Node
## Снимки карты с разных точек без оружия и экрана игрока. Аргумент: папка.

const VIEWS := [
	["start", Vector3(0, 1.7, 28), Vector3(0, 2.5, 0)], ["trench", Vector3(-9, 2.5, -1), Vector3(3, -2, -10)],
	["containers", Vector3(0, 1.7, -14.5), Vector3(-9, 2, -26)], ["ramp", Vector3(8, 1.7, -4), Vector3(19, 2.5, -20)],
	["crates", Vector3(-10, 1.7, 10), Vector3(-22, 2, 14)], ["tunnel", Vector3(-9, 1.7, 25), Vector3(-15, 1, 17)],
	["wall", Vector3(20, 1.7, 22), Vector3(24, 3, 20)], ["top", Vector3(-21, 4.8, -28), Vector3(6, 2, 6)],
	["ceiling", Vector3(3, 1.7, 14), Vector3(10, 14, 2)], ["pit", Vector3(-4, -1.4, -5.5), Vector3(12, -1.5, -9)],
	["floor", Vector3(2, 1.7, 9), Vector3(4, 0, 5.5)], ["side", Vector3(15, 1.7, 17), Vector3(20, 1.5, 6)],
]


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	add_child(preload("res://world/test_room.gd").new())
	var cam := Camera3D.new()
	cam.fov = 75.0
	add_child(cam)
	cam.make_current()
	for v: Array in VIEWS:
		cam.look_at_from_position(v[1], v[2])
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + v[0] + ".png")
	get_tree().quit()
