extends Node
## Прогулка для записи звука: тишина отсека, бег, прыжки, присед, разный пол, чужие шаги рядом и за стеной, выстрел.
## Запись: godot --path game --write-movie <файл.avi> --fixed-fps 30 res://tests/sound_demo.tscn. Печатает, что когда звучит. Аргументы: dry без гула, shots только выстрелы, bullets только пули.

const Rules = preload("res://core/rules.gd")
const Puppet = preload("res://net/puppet.gd")

var p: CharacterBody3D
var main: Node
var label := Label.new()
var t := 0.0


func _ready() -> void:
	seed(5)
	Rules.deathmatch = false
	Tuning.reset() # свои настройки не читаем и не пишем
	Tuning.values.enemies = 0.0
	Tuning.values.volume = 100.0
	Tuning.values.max_fps = 0.0
	Tuning.changed.emit()
	main = load("res://main.tscn").instantiate()
	main.get_node("Director").manual = true
	add_child(main)
	p = main.get_node("Player")
	p.mouse_look = false
	p.get_node("Steps").made.connect(func(kind: String, surface: String, db: float) -> void: print("   %.2f %s %s %.0f" % [t, kind, surface, db]))
	if "dry" in OS.get_cmdline_user_args():
		for n: Node in main.get_node("Room").get_children():
			if n is AudioStreamPlayer or n.get_script() == preload("res://world/ambience.gd"):
				n.queue_free()
	var ui := CanvasLayer.new()
	add_child(ui)
	label.position = Vector2(24, 90)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	ui.add_child(label)

	if "bullets" in OS.get_cmdline_user_args():
		await bullets()
		get_tree().quit()
		return
	if not "shots" in OS.get_cmdline_user_args():
		await part("гул отсека", Vector3(0, 0.02, 28), 0.0, [], 4.0)
		await part("бег по палубе", Vector3(0, 0.02, 30), 0.0, ["forward"], 2.4)
		await part("присед", Vector3(0, 0.02, 28), 0.0, ["crouch", "forward"], 2.5)
		await part("прыжки", Vector3(0, 0.02, 24), 0.0, ["jump", "forward"], 2.4)
		await part("контейнер", Vector3(22, 4.02, -28.5), PI / 2 + 0.0, ["forward"], 0.75)
		await part("контейнер", Vector3(16, 4.02, -28.5), -PI / 2, ["forward"], 0.75)
		await part("решётка в яме", Vector3(-5, -2.98, -11), -PI / 2, ["forward"], 1.6)
		await part("ящик", Vector3(-20, 1.22, 19.6), 0.0, ["forward"], 0.25)
		await walk("чужой пробегает рядом", Vector3(0, 0.02, 24), 0.0, Vector3(-9, 0, 19), Vector3(9, 0, 19), 5.0)
		await walk("чужой в яме, за краем палубы", Vector3(0, 0.02, 6), 0.0, Vector3(-5, -3, -8.5), Vector3(5, -3, -8.5), 5.0)
		await walk("так же далеко, но открыто", Vector3(0, 0.02, 24), 0.0, Vector3(-7, 0, 9.5), Vector3(7, 0, 9.5), 5.0)
	await shots("бот стреляет рядом", Vector3(0, 0.02, 24), Vector3(0, 0, 19), "")
	await shots("бот стреляет далеко", Vector3(0, 0.02, 24), Vector3(0, 0, -1), "")
	await shots("бот стреляет в яме", Vector3(0, 0.02, 10), Vector3(0, -3, -8.5), "")
	await shots("чужой АК далеко", Vector3(0, 0.02, 24), Vector3(0, 0, -1), "gun")
	await shots("чужой АК в яме", Vector3(0, 0.02, 10), Vector3(0, -3, -8.5), "gun")
	mark("выстрел")
	p.weapon.pull_trigger()
	await wait(2.0)
	mark("конец")
	get_tree().quit()


func _physics_process(delta: float) -> void:
	t += delta


func mark(text: String) -> void:
	print("%.2f|%s" % [t, text])
	label.text = text


func wait(sec: float) -> void:
	var end := t + sec
	while t < end:
		await get_tree().physics_frame


func part(text: String, at: Vector3, yaw: float, keys: Array, sec: float) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.reset_physics_interpolation()
	await wait(0.3)
	mark(text)
	for k: String in keys:
		Input.action_press(k)
	await wait(sec)
	for k: String in keys:
		Input.action_release(k)
	mark("")
	await wait(0.4)


func bullets() -> void:
	var fx: Node3D = p.weapon.fx
	for row: Array in [
		["палуба", Vector3(0, 0.02, 28), 0.0, -0.35], ["стена в 4 м", Vector3(0, 0.02, 28), PI, 0.0], ["контейнер", Vector3(19.5, 0.02, 2), PI, 0.0],
		["ящик", Vector3(11.5, 0.02, 25), 0.0, -0.1], ["решётка", Vector3(-3, -2.98, -8.5), 0.0, -0.6], ["стена в 40 м", Vector3(0, 0.02, 8), PI, 0.15],
	]:
		await part("место", row[1], row[2], [], 0.1)
		p.pitch = row[3]
		await wait(0.2)
		mark("только удар: " + row[0])
		for i in 3:
			var from: Vector3 = p.camera.global_position
			var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - p.camera.global_basis.z * 90.0, 1, [p.get_rid()]))
			fx.impact(hit.position, hit.normal)
			await wait(0.35)
		mark("вместе с выстрелом: " + row[0])
		for i in 3:
			p.weapon.pull_trigger()
			await wait(0.35)
		print("      звучало: ", fx.last_knock)
	p.pitch = 0.0
	await part("место", Vector3(0, 0.02, 20), 0.0, [], 0.1)
	mark("пули мимо уха")
	for x: float in [0.4, -1.0, 2.0]:
		fx.pass_by(Vector3(x, 1.6, 0), Vector3(x, 1.6, 31.9))
		await wait(0.4)
	print("      свистов: ", fx.whizzes)
	for x: float in [0.8, 2.0]:
		mark("заряд бота мимо, %.1f м" % absf(x))
		var bolt: Node3D = preload("res://enemies/bolt.gd").new()
		bolt.player = p
		bolt.ghost = true
		main.add_child(bolt)
		bolt.launch(Vector3(x, 1.6, 0), Vector3(0, 0, 1))
		await wait(1.9)
	mark("конец")


func shots(text: String, me: Vector3, at: Vector3, kind: String) -> void:
	p.global_position = me
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.reset_physics_interpolation()
	var who := Puppet.new()
	who.show_row({pos = at, vel = Vector3.ZERO, yaw = PI, lean = 0.0, charge = 0.0, flags = 0, aim = Vector3.INF})
	main.add_child(who)
	await wait(0.4)
	mark(text)
	for i in 3:
		if kind == "gun":
			who.play_shot(p.weapon.shot_sound(5))
		else:
			who.say("shoot")
		await wait(0.35)
	mark("")
	await wait(0.6)
	who.queue_free()


func walk(text: String, me: Vector3, yaw: float, from: Vector3, to: Vector3, speed: float) -> void:
	p.global_position = me
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.reset_physics_interpolation()
	var who := Puppet.new()
	who.human = true
	var dir := (to - from).normalized()
	var row := {pos = from, vel = dir * speed, yaw = atan2(-dir.x, -dir.z), lean = 0.0, charge = 0.0, flags = 0, aim = Vector3.INF}
	who.show_row(row)
	main.add_child(who)
	await wait(0.4)
	mark(text)
	var steps := from.distance_to(to) / speed * Engine.physics_ticks_per_second
	for i in int(steps):
		row.pos = from.lerp(to, i / steps)
		who.show_row(row)
		await get_tree().physics_frame
	who.queue_free()
	mark("")
	await wait(0.5)
