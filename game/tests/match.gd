extends Node
## Матч для разбора движений: бот вместо игрока против команды врагов, камера ходит за врагами.
## Четвёртый аргумент dm: каждый за себя.
## Запись: bash record_match.sh [секунд] [врагов]. Настройки пользователя не меняются.

const POINTS: Array[Vector3] = [
	Vector3(0, 0, 24), Vector3(12, 0, 14), Vector3(3, 0, 2), Vector3(-14, 0, 6), Vector3(-10, 0, 22),
	Vector3(18, 0, -14), Vector3(0, 0, -17), Vector3(-19, 3, -20), Vector3(-18, 0, -8), Vector3(14, 0, 26),
]
const Rules = preload("res://core/rules.gd")
const SHOT_TIME := 7.0
const Body = preload("res://enemies/gunner_body.gd")

var p: CharacterBody3D
var director: Node3D
var cam := Camera3D.new()
var label := Label.new()
var body := Body.new()
var length := 60.0
var t := 0.0
var _path := PackedVector3Array()
var _goal := 0
var _stuck := 0.0
var bot_stuck := 0
var _target: Node3D
var _fire_t := 1.0
var _aim_off := Vector2.ZERO
var _star: Node3D # за кем камера
var _star_t := 0.0
var _side := 1.0
var _stats := {}


func _ready() -> void:
	seed(int(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 else 7)
	var args := OS.get_cmdline_user_args()
	length = float(args[0]) if args.size() > 0 else 60.0
	Rules.deathmatch = args.size() > 3 and args[3] == "dm"
	Rules.opponents = int(args[1]) if args.size() > 1 else 4
	Rules.frags = 999
	Rules.minutes = 99.0
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	main.get_node("Hud").visible = false
	p = main.get_node("Player")
	director = main.get_node("Director")
	Tuning.values.enemies = float(args[1]) if args.size() > 1 else 4.0
	Tuning.auto_hop = false
	Tuning.vsync = false # только на время записи, файл настроек не трогаем
	Tuning.values.max_fps = 0.0
	Tuning.changed.emit()
	p.weapon.visible = false
	p.add_child(body)
	body.color = Color(0.1, 0.9, 1.0)
	body.setup(p, 0.0)
	for part: RigidBody3D in body.parts.values():
		part.collision_layer = 0
	add_child(cam)
	cam.fov = 60.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.make_current()
	var ui := CanvasLayer.new()
	add_child(ui)
	label.position = Vector2(24, 16)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	ui.add_child(label)


func _physics_process(delta: float) -> void:
	t += delta
	_drive(delta)
	body.pose(delta, p.velocity, p.yaw, _target.global_position + Vector3.UP * 1.3 if is_instance_valid(_target) else Vector3.INF, 0.0)
	for g: Node3D in director.living():
		_measure(g, delta)
	if t > length:
		_report()
		get_tree().quit()


func _drive(delta: float) -> void:
	if not Rules.deathmatch:
		p.health = 1e9
	var seen: Array = director.living().filter(func(g: Node3D) -> bool: return g._can_see(p))
	seen.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(p.global_position) < b.global_position.distance_to(p.global_position))
	_target = seen[0] if not seen.is_empty() else null
	if _path.is_empty():
		_goal = (_goal + 1) % POINTS.size()
		_path = NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, POINTS[_goal], true)
	while not _path.is_empty() and Vector2(_path[0].x - p.global_position.x, _path[0].z - p.global_position.z).length() < 0.7:
		_path.remove_at(0)
	_stuck = _stuck + delta if p.horizontal_speed() < 0.5 else 0.0
	if _stuck > 1.5:
		_stuck = 0.0
		bot_stuck += 1
		_path.clear()
		return
	var walk := (_path[0] - p.global_position) if not _path.is_empty() else Vector3.ZERO
	walk.y = 0.0
	var look := walk
	if _target:
		look = _target.parts.chest.global_position - p.head_point()
	if look.length() > 0.1:
		p.yaw = rotate_toward(p.yaw, atan2(-look.x, -look.z) + _aim_off.x, delta * 9.0)
		p.pitch = atan2(look.y, Vector2(look.x, look.z).length()) + _aim_off.y if _target else 0.0
	var local := Basis(Vector3.UP, -p.yaw) * walk.normalized() * 0.75
	for row: Array in [["right", local.x], ["left", -local.x], ["back", local.z], ["forward", -local.z]]:
		if row[1] > 0.05:
			Input.action_press(row[0], row[1])
		else:
			Input.action_release(row[0])
	_fire_t -= delta
	if _target and _fire_t <= 0.0:
		_fire_t = randf_range(0.45, 0.9)
		_aim_off = Vector2(randf_range(-0.05, 0.05), randf_range(-0.04, 0.03))
		p.weapon.pull_trigger()


func _measure(g: Node3D, delta: float) -> void:
	var id := g.get_instance_id()
	var b: Node3D = g._body
	if not _stats.has(id):
		_stats[id] = {n = 0, time = {0: 0.0, 1: 0.0, 2: 0.0}, stuck = 0.0, flips = 0, side = 0.0, spin = 0.0, yaw = g._yaw, twist = 0.0, was_twist = b.twist, jump = 0.0, pose = {}, path = 0.0, air = 0.0}
	var s: Dictionary = _stats[id]
	s.n += 1
	s.time[g.state] += delta
	var v := Vector3(g.velocity.x, 0, g.velocity.z)
	s.path += v.length() * delta
	if g.state == g.State.HUNT and v.length() < 0.3:
		s.stuck += delta
	var right := v.dot(Basis(Vector3.UP, g._yaw).x)
	if absf(right) > 1.0:
		if s.side != 0.0 and signf(right) != s.side:
			s.flips += 1
		s.side = signf(right)
	s.spin = maxf(s.spin, absf(wrapf(g._yaw - s.yaw, -PI, PI)) / delta)
	s.yaw = g._yaw
	s.twist = maxf(s.twist, absf(wrapf(b.twist - s.was_twist, -PI, PI)) / delta)
	s.was_twist = b.twist
	if not g.is_on_floor():
		s.air += delta
	# Рывки: насколько быстро кости мечутся относительно тела.
	for bone: String in ["Head", "hand_r", "foot_l", "foot_r", "calf_l", "calf_r"]:
		var at: Vector3 = b.skeleton.get_bone_global_pose(b._bones[bone]).origin
		if s.pose.has(bone) and s.n > 30 and b._flash <= 0.0 and b._bend.calf_l[0].length() + b._bend.calf_r[0].length() < 0.05: # не во время попадания
			var speed := at.distance_to(s.pose[bone]) / delta
			if speed > s.jump:
				s.jump = speed
				s.who = "%s на %.2f с" % [bone, t]
		s.pose[bone] = at


func _process(delta: float) -> void:
	_star_t -= delta
	var lost: bool = not is_instance_valid(_star) or (not _star.alive and _star._dead_t > 2.5)
	if _star_t <= 0.0 or lost:
		_star_t = SHOT_TIME
		_side = -_side
		var list: Array = director.living()
		list.erase(_star)
		# Интереснее тот, кто дерётся.
		list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.state > b.state)
		_star = list[0] if not list.is_empty() else null
	if not is_instance_valid(_star):
		return
	var at: Vector3 = _star.get_global_transform_interpolated().origin + Vector3.UP
	if not _star.alive:
		at = _star.parts.pelvis.global_position + Vector3.UP * 0.3
	var facing := Basis(Vector3.UP, _star._yaw)
	var off := (facing * Vector3(_side * 3.6, 0, -2.6)) + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(at, at + off, 1)
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	var want: Vector3 = hit.position - off.normalized() * 0.25 if hit else at + off
	cam.global_position = want if _star_t > SHOT_TIME - 0.05 else cam.global_position.lerp(want, 1.0 - exp(-3.0 * delta))
	cam.look_at(at)
	var names := ["спокоен", "ищет", "бой"]
	label.text = "%.1f с   враг %d из %d   %s   %.1f м/с" % [t, director.living().find(_star) + 1, director.living().size(),
		names[_star.state] if _star.alive else "убит", Vector2(_star.velocity.x, _star.velocity.z).length()]


func _report() -> void:
	if Rules.deathmatch:
		for f: RefCounted in get_node("Main/Deathmatch").table():
			print("счёт %s: убил %d, погиб %d" % [f.name, f.kills, f.deaths])
	print("убито: ", director.kills, ", бот застревал ", bot_stuck, ", бот у ", p.global_position)
	for s: Dictionary in _stats.values():
		var sum: float = s.time[0] + s.time[1] + s.time[2]
		print("жил %.1f с (спокоен %.1f, ищет %.1f, бой %.1f), прошёл %.1f м, стоял на поиске %.1f, смен стрейфа %d, разворот до %.0f рад/с, ноги до %.0f рад/с, в воздухе %.2f, рывок %.1f м/с (%s)" % [
			sum, s.time[0], s.time[1], s.time[2], s.path, s.stuck, s.flips, s.spin, s.twist, s.air, s.jump, s.get("who", "")])
