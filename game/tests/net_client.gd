extends Node
## Сетевой игрок без человека: проходит обычный путь входа, бегает и стреляет, печатает, что видел.
## godot --headless --path game res://tests/net_client.tscn -- <имя> <адрес> <секунд> [idle|fight|pose|cheat|junk|old] [задержка, мс] [вид]
## old: здоровается как игра первой версии, без вида. В итоге people: имя человека и вид, в котором его видно.

const Rules = preload("res://core/rules.gd")
const Link = preload("res://net/link.gd")

var link := Link.new()
var p: CharacterBody3D
var net: Node
var dm: Node
var mode := "fight"
var seen := {hits = 0, kills = 0, deaths = 0, hurt = 0, bolts = 0, shots = 0, back = 0, overs = 0, new = 0, moved = 0.0, worst_gap = 0.0, corpse = 0, optimus = 0, spetsnaz = 0, people = {}}
var _was := {}
var _t := 0.0
var _shot_t := 1.0
var _path := PackedVector3Array()
var _end := 20.0


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_end = float(a[2])
	mode = a[3] if a.size() > 3 else "fight"
	process_mode = Node.PROCESS_MODE_ALWAYS
	link.lag = float(a[4]) / 1000.0 if a.size() > 4 else 0.0
	var hello := [1, a[0]] if mode == "old" else [Link.VERSION, a[0], int(a[5]) if a.size() > 5 else 0]
	var state := {done = false}
	link.joined.connect(func(_w: Array) -> void: link.to_server(Link.HELLO, hello))
	var first := func(_w: Array, op: int, data: PackedByteArray) -> void:
		if op == Link.REFUSE:
			print("%s ОТКАЗ: %s" % [a[0], bytes_to_var(data)[0]])
			get_tree().quit()
		elif op == Link.WELCOME:
			var w: Array = bytes_to_var(data)
			Rules.welcome = {id = w[0], frags = w[1], weapons = w[2], tuning = w[3], kits = w[4], over = w[5], pause = w[6]}
			link.hold = true
			state.done = true
	link.message.connect(first)
	print(a[0], " адрес принят: ", link.join(a[1]) == OK)
	var from := Time.get_ticks_msec()
	while not state.done:
		link.poll()
		await get_tree().process_frame
		if Time.get_ticks_msec() - from > 6000:
			print(a[0], " НЕТ ОТВЕТА")
			get_tree().quit()
			return
	link.message.disconnect(first)
	link.message.connect(_watch)
	Rules.online = link
	Rules.deathmatch = true
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	p = main.get_node("Player")
	net = main.get_node("Online")
	dm = main.get_node("Deathmatch")
	p.weapon.target_hit.connect(func(_k: String) -> void: seen.hits += 1)
	print("%s вошёл: ствол %s, разрешено %d" % [a[0], p.weapon.spec.id, p.weapon.allowed])


## Связь пропала: игра сама уходит в меню и выгружает эту сцену.
func _exit_tree() -> void:
	if Rules.notice != "":
		print("%s ВЫШЕЛ В МЕНЮ: %s" % [OS.get_cmdline_user_args()[0], Rules.notice])
		get_tree().quit()


func _watch(_w: Array, op: int, data: PackedByteArray) -> void:
	match op:
		Link.HURT: seen.hurt += 1
		Link.BOLT: seen.bolts += 1
		Link.SHOT: seen.shots += 1
		Link.MOVE_BACK: seen.back += 1
		Link.OVER: seen.overs += 1
		Link.NEW_MATCH: seen.new += 1
		Link.KILL:
			var m: Array = bytes_to_var(data)
			seen.kills += int(m[0] == net._me)
			seen.deaths += int(m[2] == net._me)


func _physics_process(delta: float) -> void:
	if p == null:
		return
	_t += delta
	# Насколько рывками едут чужие: скачок за тик против скорости.
	for id: int in net._puppets:
		var o: Variant = net._puppets[id]
		if is_instance_valid(o) and o.alive:
			if o.kind == 1 and o._body.kind == 1:
				seen.optimus = 1
			if o.kind == 2 and o._body.kind == 2:
				seen.spetsnaz = 1
			if o.human and o.kind == o._body.kind and net._names.has(id):
				seen.people[net._names[id].name] = o.kind
			if _was.has(id) and _was[id][1] == o.life:
				var gone: float = o.global_position.distance_to(_was[id][0])
				seen.moved += gone
				if _t > 2.0:
					seen.worst_gap = maxf(seen.worst_gap, gone)
			_was[id] = [o.global_position, o.life]
	if mode == "pose": # присел и выглядывает
		Input.action_press("crouch")
		Input.action_press("lean_right")
	if mode == "junk":
		for i in 5:
			var junk := PackedByteArray()
			for k in randi() % 80:
				junk.append(randi() % 256)
			link.to_server(randi() % 24, junk, i % 2 == 0)
		link.to_server(Link.FIRE, [net._life, 99, Vector3(NAN, 0, 0), Vector3.ZERO, INF])
		link.to_server(Link.RELOADED, [-5])
	if mode == "cheat" and int(_t * 120.0) % 240 == 0 and not p.dead:
		p.global_position += Vector3(0, 0, -25)
	if mode == "fight" and not p.dead and not dm.over:
		_fight(delta)
	if _t > _end:
		var rows := []
		for f: RefCounted in dm.table():
			rows.append("%s%s %d/%d" % [f.name, "*" if f.human else "", f.kills, f.deaths])
		print("%s ИТОГ пинг %d, %s | %s" % [OS.get_cmdline_user_args()[0], net.ping, seen, ", ".join(rows)])
		get_tree().quit()


func _fight(delta: float) -> void:
	var target: Node3D = null
	for id: int in net._puppets:
		var o: Variant = net._puppets[id]
		if not is_instance_valid(o) or not o.alive or not o.is_inside_tree():
			continue
		var q := PhysicsRayQueryParameters3D.create(p.head_point(), o.parts.chest.global_position, 1)
		q.exclude = [p.get_rid()]
		if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty() and (target == null or p.global_position.distance_to(o.global_position) < p.global_position.distance_to(target.global_position)):
			target = o
	if _path.is_empty():
		var map := p.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, p.global_position, NavigationServer3D.map_get_random_point(map, 1, true), true)
	while not _path.is_empty() and Vector2(_path[0].x - p.global_position.x, _path[0].z - p.global_position.z).length() < 0.7:
		_path.remove_at(0)
	var walk := _path[0] - p.global_position if not _path.is_empty() else Vector3.ZERO
	walk.y = 0.0
	var look: Vector3 = target.parts.chest.global_position - p.camera.global_position if target else walk
	if look.length() > 0.1:
		p.yaw = atan2(-look.x, -look.z)
		p.pitch = atan2(look.y, Vector2(look.x, look.z).length()) if target else 0.0
	var local := Basis(Vector3.UP, -p.yaw) * walk.normalized()
	for row: Array in [["right", local.x], ["left", -local.x], ["back", local.z], ["forward", -local.z]]:
		if row[1] > 0.05:
			Input.action_press(row[0], row[1])
		else:
			Input.action_release(row[0])
	_shot_t -= delta
	if target and _shot_t <= 0.0:
		_shot_t = 0.35
		p.recoil = Vector2.ZERO
		p.weapon.pull_trigger()
