extends Node
## Снимки врага крупным планом: стойка, прицел, бег, стрейф, попадание, падение. После папки можно добавить optimus, spetsnaz, kiborg_black, kiborg_white или cowgirl.

var main: Node
var p: CharacterBody3D
var g: Node3D
var cam := Camera3D.new()
var out: String


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	p = main.get_node("Player")
	p.health = 1e9
	p.global_position = Vector3(0, 0.05, 29)
	p.reset_physics_interpolation()
	main.get_node("Hud").visible = false
	p.weapon.visible = false
	add_child(cam)
	cam.fov = 40.0
	cam.make_current()
	g = main.get_node("Director").spawn_at(Vector3(0, 0.05, 17), maxi(["", "optimus", "spetsnaz", "kiborg_black", "kiborg_white", "cowgirl"].find(OS.get_cmdline_user_args()[-1]), 0))
	g._yaw = PI
	g._wait = 999.0
	g.set_physics_process(false)
	await wait(0.5)
	# Позы ставим сами: мозги выключены, кадр не зависит от случая.
	for shot_row: Array in [
		["calm", Vector3.ZERO, false], ["aim", Vector3.ZERO, true], ["walk", Vector3(0, 0, 1.8), false],
		["run", Vector3(0, 0, 5.5), false], ["strafe_l", Vector3(-3.8, 0, 0), true], ["strafe_r", Vector3(3.8, 0, 0), true], ["back", Vector3(1.5, 0, -3.4), true]]:
		await act(shot_row[1], shot_row[2], 100)
		await shot(shot_row[0])
	await act(Vector3.ZERO, true, 100)
	for view: Array in [["front", Vector3(0.02, 0.05, 1), 3.2, 0.95], ["rear", Vector3(-0.5, 0.2, -1), 3.2, 0.95], ["face", Vector3(0.5, 0.05, 1), 1.3, 1.5], ["grip", Vector3(-1, 0.1, 0.35), 0.9, 1.42],
			["side", Vector3(1, 0.05, 0.05), 3.2, 0.95], ["back_full", Vector3(0.02, 0.05, -1), 3.2, 0.95], ["head", Vector3(0.05, 0.02, 1), 0.85, 1.68], ["head_side", Vector3(-1, 0.02, 0.35), 0.95, 1.68]]:
		var at := g.global_position + Vector3(0, view[3], 0.4 if view[0] == "grip" else 0.0)
		cam.global_position = at + (view[1] as Vector3).normalized() * float(view[2])
		cam.look_at(at)
		await wait(0.05)
		await shot(view[0])
	# Спокойная стойка: лицо и фигура без пистолета перед ними.
	await act(Vector3.ZERO, false, 100)
	for view: Array in [["calm_front", Vector3(0.02, 0.05, 1), 3.2, 0.95], ["calm_face", Vector3(0.25, 0.0, 1), 0.85, 1.68], ["calm_side", Vector3(1, 0.05, 0.1), 3.2, 0.95]]:
		var to := g.global_position + Vector3(0, view[3], 0)
		cam.global_position = to + (view[1] as Vector3).normalized() * float(view[2])
		cam.look_at(to)
		await wait(0.05)
		await shot(view[0])
	await act(Vector3.ZERO, true, 100)
	g._body.flinch("chest", Vector3(0, 0, -1))
	await act(Vector3.ZERO, true, 6)
	await shot("flinch")
	g.hit_part(g.parts.chest, 1000.0, g.parts.chest.global_position + Vector3(0.1, 0.05, 0.1), Vector3(0, 0, -1))
	for i in 4:
		await wait([0.15, 0.25, 0.5, 1.6][i])
		look(g.parts.pelvis.global_position + Vector3.UP * 0.2, 4.0)
		await shot("fall%d" % i)
	get_tree().quit()


func act(velocity: Vector3, aiming: bool, ticks: int) -> void:
	for i in ticks:
		await get_tree().physics_frame
		g._body.pose(1.0 / 120.0, velocity, PI, p.head_point() if aiming else Vector3.INF, 0.0)
	look(g.global_position + Vector3.UP * 0.95, 3.4)


func look(at: Vector3, dist: float) -> void:
	cam.global_position = at + Vector3(0.55, 0.15, 0.85).normalized() * dist
	cam.look_at(at)
	cam.reset_physics_interpolation()


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(shot_name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var h := img.get_height()
	img = img.get_region(Rect2i(int((img.get_width() - h * 0.8) / 2.0), 0, int(h * 0.8), h))
	img.resize(560, 700)
	img.save_png(out + "/b_" + shot_name + ".png")
