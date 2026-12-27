extends Node
## Проверка движения в настоящей комнате. Один случай на процесс, их можно пускать параллельно:
## godot --headless --fixed-fps 120 --path game res://tests/movement_test.tscn -- run

const Rules = preload("res://core/rules.gd")
const Pack = preload("res://net/pack.gd")
const Body = preload("res://enemies/gunner_body.gd")

var p: CharacterBody3D
var ok := true
var director: Node3D


func _ready() -> void:
	Tuning.reset()
	var args := OS.get_cmdline_user_args()
	var case := args[0] if args.size() > 0 else ""
	Rules.deathmatch = case.begins_with("dm_")
	var main: Node = load("res://main.tscn").instantiate()
	director = main.get_node("Director")
	director.manual = true
	add_child(main)
	p = main.get_node("Player")
	await ticks(30)
	if has_method("case_" + case):
		await call("case_" + case)
	else:
		check("известный случай: " + case, false)
	print("%s %s" % ["PASS" if ok else "FAIL", case])
	get_tree().quit(0 if ok else 1)


func case_run() -> void:
	hold("forward")
	await ticks(120)
	check("бег %.2f м/с, ждём 10" % p.horizontal_speed(), absf(p.horizontal_speed() - 10.0) < 0.3)
	var diag := 0.0
	hold("right")
	await ticks(60)
	diag = p.horizontal_speed()
	check("по диагонали %.2f, не быстрее бега" % diag, diag > 9.3 and diag < 10.05)
	drop_all()
	await ticks(120)
	check("остановка: %.3f" % p.horizontal_speed(), p.horizontal_speed() < 0.05)


func case_strafe() -> void:
	var dist := {}
	for stop: float in [0.0, 8.0]: # 0: старое поведение, одно общее трение
		Tuning.values.strafe_stop = stop
		drop_all()
		place(Vector3(-12, 0.05, 26))
		await ticks(10)
		hold("right")
		await ticks(120)
		var v: float = p.horizontal_speed()
		check("стрейф %.2f м/с, ждём 9.2" % v, absf(v - 9.2) < 0.15)
		drop_all()
		var x := p.global_position.x
		await ticks(120)
		dist[stop] = p.global_position.x - x
	check("тормозной путь: был %.2f м, стал %.2f м" % [dist[0.0], dist[8.0]], dist[8.0] < dist[0.0] * 0.75)
	# Короткий шажок с зажатым наклоном: так выглядывают из-за угла.
	var tap := {}
	for lean_key: String in ["", "lean_right"]:
		place(Vector3(0, 0.05, 26))
		await ticks(10)
		if lean_key != "":
			hold(lean_key)
		hold("right")
		await ticks(12)
		Input.action_release("right")
		await ticks(90)
		tap[lean_key] = p.global_position.x
		drop_all()
	check("шажок 0.1 с: обычный %.2f м, с наклоном %.2f м" % [tap[""], tap["lean_right"]], tap["lean_right"] < tap[""] * 0.7)


func case_jump() -> void:
	var y0 := p.global_position.y
	var top := y0
	Tuning.auto_hop = false
	hold("jump")
	var takeoffs := 0
	var was_floor := true
	for i in 240:
		await ticks(1)
		top = maxf(top, p.global_position.y)
		if was_floor and not p.is_on_floor():
			takeoffs += 1
		was_floor = p.is_on_floor()
	check("высота %.2f м, ждём 1.4" % (top - y0), absf(top - y0 - 1.4) < 0.08)
	check("без автопрыжка прыжков: %d" % takeoffs, takeoffs == 1)


func case_hop() -> void:
	# Стрейф-распрыжка: вправо + плавный поворот вправо, вторая половина прыжка зеркально.
	place(Vector3(0, 0.05, 30))
	hold("forward")
	await ticks(60)
	Input.action_release("forward")
	hold("jump")
	var best := 0.0
	for i in 480:
		var right := (i / 40) % 2 == 0
		Input.action_release("left" if right else "right")
		hold("right" if right else "left")
		# Держим ввод поперёк скорости: так делает рука хорошего игрока.
		var dir := atan2(-p.velocity.x, -p.velocity.z)
		p.yaw = dir + (0.01 if right else -0.01)
		await ticks(1)
		best = maxf(best, p.horizontal_speed())
		if p.global_position.z < 0.0 or p.is_on_wall():
			break
	check("распрыжкой %.1f м/с, ждём больше 13" % best, best > 13.0)


func case_hop_pit() -> void:
	# Разгон распрыжкой должен позволять перелететь яму. Точку отрыва подбираем стартом.
	var crossed := 0
	for n in 12:
		drop_all()
		place(Vector3(0, 0.05, 31.0 - n * 1.0))
		p.yaw = 0.0
		hold("forward")
		await ticks(50)
		Input.action_release("forward")
		hold("jump")
		for i in 420:
			var right := ((i + 20) / 40) % 2 == 0
			Input.action_release("left" if right else "right")
			hold("right" if right else "left")
			p.yaw = atan2(-p.velocity.x, -p.velocity.z) + (0.01 if right else -0.01)
			await ticks(1)
			if p.global_position.y < -0.5 or p.is_on_wall():
				break
			if p.global_position.z < -13.5:
				crossed += 1
				break
	check("яма перепрыгнута в %d заходах из 12" % crossed, crossed > 0)


func case_stairs() -> void:
	place(Vector3(-19, 0.05, -5))
	hold("forward")
	var slow := 99.0
	for i in 170:
		await ticks(1)
		if i > 40 and p.global_position.z > -17.0:
			slow = minf(slow, p.horizontal_speed())
	check("поднялся на %.2f, ждём 3" % p.global_position.y, absf(p.global_position.y - 3.0) < 0.05)
	check("не спотыкался: минимум %.1f м/с" % slow, slow > 8.5)


func case_ramps() -> void:
	place(Vector3(19, 0.05, -1))
	hold("forward")
	await ticks(260)
	check("длинная рампа: %.2f, ждём 4" % p.global_position.y, absf(p.global_position.y - 4.0) < 0.05)
	place(Vector3(19.5, 0.05, 18))
	await ticks(130)
	# Рампа на 3 м, потом площадка и спуск: смотрим максимум за проход.
	place(Vector3(19.5, 0.05, 18))
	var top := 0.0
	for i in 130:
		await ticks(1)
		top = maxf(top, p.global_position.y)
	check("крутая рампа: %.2f, ждём 3" % top, top > 2.95 and top < 4.0)


## Рампа в нижний ангар: вниз и вверх без спотыканий, проём 9 м бегом не перепрыгнуть, упавший выходит.
func case_pit() -> void:
	for row: Array in [["вниз", Vector3(16, 0.05, -8.5), PI / 2, -20.0, -14.0], ["вверх", Vector3(-21, -13.95, -8.5), -PI / 2, 15.0, 0.0]]:
		drop_all()
		place(row[1])
		p.yaw = row[2]
		hold("forward")
		var slow := 99.0
		var air := 0
		var worst_air := 0
		var top := -99.0
		var goal: float = row[3]
		for i in 700:
			await ticks(1)
			if i > 40:
				slow = minf(slow, p.horizontal_speed())
				air = 0 if p.is_on_floor() else air + 1
				worst_air = maxi(worst_air, air)
				top = maxf(top, p.global_position.y)
			if (p.global_position.x - goal) * signf(goal - row[1].x) > 0.0:
				break
		drop_all()
		await ticks(40)
		check("%s: дошёл до %s" % [row[0], p.global_position], absf(p.global_position.y - row[4]) < 0.05 and absf(p.global_position.x - goal) < 3.0)
		check("%s: минимум %.1f м/с, в воздухе подряд %d тиков, выше всего %.2f" % [row[0], slow, worst_air, top], slow > 8.5 and worst_air < 30 and top < 0.6)
	for x: float in [-4.0, 0.0, 4.0]:
		drop_all()
		place(Vector3(x, 0.05, 6))
		p.yaw = 0.0
		hold("forward")
		var low := 0.0
		for i in 320:
			if p.global_position.z < -3.6 and low >= -1.0:
				hold("jump")
			await ticks(1)
			low = minf(low, p.global_position.y)
			if low < -1.0: # провалился: клавиши отпущены, иначе уйдёт под плиту мимо рампы
				drop_all()
		drop_all()
		await ticks(60)
		var ramp_y := -14.0 + (x + 18.0) * 14.0 / 30.0
		check("x %.0f: обычным бегом не перепрыгнуть, упал на рампу: %s" % [x, p.global_position], low < -1.0 and p.global_position.z > -13.0 and p.global_position.z < -4.0 and absf(p.global_position.y - ramp_y) < 0.3)
		p.yaw = -PI / 2
		hold("forward")
		for i in 500:
			await ticks(1)
			if p.global_position.x > 14.0:
				break
		drop_all()
		await ticks(30)
		check("вышел по рампе: %s" % p.global_position, p.global_position.x > 13.0 and absf(p.global_position.y) < 0.05)


func case_crouch() -> void:
	hold("crouch")
	hold("forward")
	await ticks(90)
	check("в приседе %.2f м/с, ждём 4" % p.horizontal_speed(), absf(p.horizontal_speed() - 4.0) < 0.2)
	check("глаза на %.2f, ждём 1.0" % p.eye_height(), absf(p.eye_height() - 1.0) < 0.02)
	drop_all()
	await ticks(60)
	check("встал: %.2f" % p.eye_height(), not p.crouched and absf(p.eye_height() - 1.6) < 0.02)
	place(Vector3(-13.5, 0.05, 23))
	hold("forward")
	await ticks(90)
	check("стоя в лаз не войти: z %.1f" % p.global_position.z, p.global_position.z > 21.0)
	hold("crouch")
	await ticks(120)
	Input.action_release("crouch")
	await ticks(20)
	var z := p.global_position.z
	check("в лазу z %.1f не встаёт" % z, p.crouched and z > 14.0 and z < 21.0)
	await ticks(240)
	check("после лаза встал", not p.crouched and p.global_position.z < 14.0)


func case_crouch_jump() -> void:
	Tuning.auto_hop = false
	for mode: String in ["jump", "crouch_jump", "together", "crouch_first"]:
		drop_all()
		place(Vector3(11.5, 0.05, 29.0))
		hold("forward")
		while p.global_position.z > 24.6:
			await ticks(1)
		if mode == "crouch_first":
			hold("crouch")
			await ticks(7)
		hold("jump")
		if mode == "together":
			hold("crouch")
		var landed := 0.0
		for i in 80:
			if i == 12 and mode == "crouch_jump":
				hold("crouch")
			await ticks(1)
			if p.is_on_floor():
				landed = maxf(landed, p.global_position.y)
		var on_top := absf(landed - 1.8) < 0.05
		check("%s: приземлился на %.2f" % [mode, landed], on_top == (mode != "jump"))
	# Дёрганье приседа в воздухе не должно поднимать выше.
	drop_all()
	place(Vector3(0, 0.05, 26))
	await ticks(10)
	hold("jump")
	var top := 0.0
	for i in 100:
		if i > 3:
			if i % 4 < 2:
				hold("crouch")
			else:
				Input.action_release("crouch")
		await ticks(1)
		top = maxf(top, p.global_position.y)
	check("частый присед: %.2f, не выше 2.0" % top, top < 2.05)


func case_lean() -> void:
	hold("lean_left")
	await ticks(60)
	check("влево %.2f" % p.lean, absf(p.lean + 0.6) < 0.02)
	Input.action_release("lean_left")
	hold("lean_right")
	await ticks(60)
	check("вправо %.2f" % p.lean, absf(p.lean - 0.6) < 0.02)
	check("тело на месте", absf(p.global_position.x) < 0.01)
	place(Vector3(23.55, 0.05, 26))
	await ticks(30)
	check("у стены только %.2f" % p.lean, p.lean < 0.3)
	drop_all()
	await ticks(90)
	check("вернулся: %.3f" % p.lean, absf(p.lean) < 0.01)


func case_pistol() -> void:
	var gun: Node3D = p.weapon
	place(Vector3(0, 0.05, 26))
	p.yaw = PI # смотрим в южную стену, z = 32
	Tuning.values.pistol_spread = 0.0
	await ticks(30)
	gun.pull_trigger()
	await ticks(3)
	check("один щелчок, один патрон: %d" % gun.ammo, gun.ammo == 14)
	check("след на стене под прицелом: %s" % gun.fx.last_hit, gun.fx.last_hit.distance_to(Vector3(0, 1.6, 32)) < 0.03)
	check("прицел подбросило", p.recoil.x > 0.01)
	await ticks(120)
	check("прицел вернулся", p.recoil.x < 0.001)
	# Щёлкаем каждый тик целую секунду: темп ограничен затвором.
	var before: int = gun.ammo
	for i in 120:
		gun.pull_trigger()
		await ticks(1)
	var shots: int = before - gun.ammo
	check("за секунду %d выстрелов, не больше 10" % shots, shots >= 8 and shots <= 10)
	while gun.ammo > 0:
		gun.pull_trigger()
		await ticks(15)
	var holes: int = gun.fx.hole_count
	check("следов %d из 15" % holes, holes == 15)
	check("пустой: затвор открыт", gun._model.slide.position.z > 0.03)
	gun.pull_trigger()
	await ticks(10)
	check("пустой не стреляет, но перезаряжается", gun.fx.hole_count == holes and gun.reloading)
	gun.pull_trigger()
	await ticks(200)
	check("снова %d, затвор закрыт" % gun.ammo, gun.ammo == 15 and gun._model.slide.position.z < 0.001)
	# Стреляем больше запаса следов и гильз: ничего не должно копиться.
	for i in 100:
		gun.ammo = 15
		gun.pull_trigger()
		await ticks(15)
	check("следов в памяти %d, гильз %d" % [gun.fx._holes.size(), gun.fx._shells.size()], gun.fx._holes.size() == 80 and gun.fx._shells.size() == 24)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	p.mouse_look = false
	gun.ammo = 15
	gun._unhandled_input(click)
	await ticks(20)
	check("при открытом меню не стреляет", gun.ammo == 15)


## Руки не отстают от пистолета, новый магазин приносит левая ладонь.
func case_hands() -> void:
	var gun: Node3D = p.weapon
	var hands: Node3D = gun._hands
	var sk: Skeleton3D = hands.skeleton
	var left := sk.find_bone("hand_l")
	place(Vector3(0, 0.05, 26))
	await ticks(30)
	# Рамка сплошная: луч сбоку упирается в неё над рукоятью, у хвостовика и под стволом.
	var gaps := 0
	for at: Vector2 in [Vector2(-45, -30), Vector2(-70, -25), Vector2(-20, -20), Vector2(60, -20)]:
		var found := false
		for part in gun._model.get_children():
			if part is MeshInstance3D and part.mesh is ArrayMesh:
				var tri: TriangleMesh = part.mesh.generate_triangle_mesh()
				if not tri.intersect_ray(part.transform.affine_inverse() * Vector3(-0.0135, at.y * 0.001, -at.x * 0.001), Vector3.RIGHT).is_empty():
					found = true
		gaps += 0 if found else 1
	check("дыр в рамке: %d" % gaps, gaps == 0)
	var hold_l := sk.get_bone_global_pose(left).origin
	var trigger_at: Vector3 = gun._model.trigger.position + Vector3(0, -0.018, 0)
	var j: PackedVector3Array = hands.joints("r", "index")
	var tip := j[3]
	var pad := Geometry3D.get_closest_point_to_segment(trigger_at, j[2], j[3]) # толщина пальца 8 мм, спуска 2 мм
	check("подушечка пальца на спуске: %.0f мм" % (pad.distance_to(trigger_at) * 1000.0), pad.distance_to(trigger_at) < 0.014)
	gun.pull_trigger()
	await ticks(3)
	check("палец нажал: %.1f мм" % (hands.joints("r", "index")[3].distance_to(tip) * 1000.0), hands.joints("r", "index")[3].distance_to(tip) > 0.0005)
	await ticks(40)
	gun.start_reload()
	var worst := 0.0
	var jump := 0.0
	var last := sk.get_bone_global_pose(left).origin
	while gun.reloading:
		await ticks(1)
		var now := sk.get_bone_global_pose(left).origin
		jump = maxf(jump, now.distance_to(last))
		last = now
		if gun._reload_t > 0.52 and gun._reload_t < 0.72:
			var base: Vector3 = gun._model.mag.position + Vector3(0, -0.125, 0.071)
			worst = maxf(worst, absf((now - base).length() - 0.074))
	check("магазин в ладони, расхождение %.1f мм" % (worst * 1000.0), worst < 0.012)
	check("рука не прыгает: %.0f мм за шаг" % (jump * 1000.0), jump < 0.05)
	await ticks(10)
	check("рука вернулась на рукоять", sk.get_bone_global_pose(left).origin.distance_to(hold_l) < 0.001)
	check("патронов 15", gun.ammo == 15)


## Все стволы: смена клавишами и колесом, темп, очереди, патроны, перезарядка, руки.
func case_arsenal() -> void:
	var gun: Node3D = p.weapon
	var sk: Skeleton3D = gun._hands.skeleton
	var left := sk.find_bone("hand_l")
	place(Vector3(0, 0.05, 26))
	p.yaw = PI
	await ticks(30)
	for i in gun.Arsenal.LIST.size():
		var row: Dictionary = gun.Arsenal.LIST[i]
		if i > 0:
			press_key(KEY_1 + i)
			gun.pull_trigger()
			await ticks(10)
			check("%s: при смене не стреляет" % row.name, gun.ammo == gun.mag_size)
			await ticks(50)
		check("%s в руках, патронов %d" % [row.name, gun.ammo], gun.spec == row and gun.ammo == row.mag and gun._model.visible)
		# Кнопка зажата: автомат держит темп, пистолет стреляет один раз.
		Input.action_press("fire")
		gun.trigger_held = true
		gun.pull_trigger()
		var n := 0
		await ticks(60)
		n = row.mag - gun.ammo
		var want: float = minf(0.5 / row.interval, row.mag) if row.auto else 1.0
		check("%s: за полсекунды %d, ждали %.1f" % [row.name, n, want], absf(n - want) <= 1.3)
		Input.action_release("fire")
		await ticks(30)
		var after: int = gun.ammo
		await ticks(30)
		check("%s: отпустил, молчит" % row.name, gun.ammo == after)
		while gun.ammo > 0:
			gun.pull_trigger()
			await ticks(1)
		await ticks(40)
		while gun._cooldown > 0.0:
			await ticks(1)
		gun.start_reload()
		var jump := 0.0
		var last := sk.get_bone_global_pose(left).origin
		var steps := 0
		var pulled := 0.0
		while gun.reloading and steps < 600:
			await ticks(1)
			steps += 1
			var now := sk.get_bone_global_pose(left).origin
			jump = maxf(jump, now.distance_to(last))
			last = now
			if gun._phase() > 0.9:
				pulled = maxf(pulled, gun._model.slide.position.z)
		check("%s: перезарядка %.2f с, рука %.0f мм за шаг" % [row.name, steps / 120.0, jump * 1000.0], absf(steps / 120.0 - row.reload) < 0.04 and jump < 0.05)
		check("%s: затвор взведён и закрыт" % row.name, pulled > 0.02 and gun._model.slide.position.z < 0.001 and gun.ammo == row.mag)
	# Патроны в отложенном стволе помнятся, перезарядка при смене сбрасывается.
	press_key(KEY_7)
	await ticks(60)
	gun.pull_trigger()
	await ticks(20)
	gun.start_reload()
	await ticks(20)
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await ticks(60)
	check("колесо вниз: по кругу к Беретте", gun.index == 0 and not gun.reloading)
	wheel(MOUSE_BUTTON_WHEEL_UP)
	wheel(MOUSE_BUTTON_WHEEL_UP)
	await ticks(60)
	check("вернулся М-4, патронов %d" % gun.ammo, gun.index == 6 and gun.ammo == 29)
	for k: Key in [KEY_2, KEY_5, KEY_3, KEY_6]: # быстро перебираем
		press_key(k)
		await ticks(7)
	await ticks(60)
	var shown := 0
	for m in gun._models:
		shown += int(m.visible)
	check("после быстрого перебора в руках %s, видно стволов: %d" % [gun.spec.name, shown], gun.index == 5 and shown == 1)
	p.respawn()
	press_key(KEY_7)
	await ticks(60)
	check("после смерти патроны полные", gun.ammo == 30)
	p.mouse_look = false
	press_key(KEY_1)
	await ticks(60)
	check("при открытом меню ствол не меняется", gun.index == 6)


## Снайперская винтовка: правая кнопка, приближение, точность, затвор, возврат прицела.
func case_sniper() -> void:
	var gun: Node3D = p.weapon
	place(Vector3(0, 0.05, 26))
	p.yaw = PI
	await ticks(30)
	right_click()
	await ticks(30)
	check("у Беретты прицела нет", gun.zoom == 1.0 and not gun.in_scope)
	press_key(KEY_8)
	await ticks(60)
	var wide: float = p.camera.fov
	var worst := 0.0
	for i in 4: # от бедра пули летят мимо
		gun.pull_trigger()
		await ticks(5)
		worst = maxf(worst, gun.fx.last_hit.distance_to(Vector3(0, 1.6, 32)))
		await ticks(200)
	check("от бедра разброс %.2f м на 6 м" % worst, worst > 0.05 and worst < 0.45)
	right_click()
	await ticks(40)
	check("первое приближение: %.1f, обзор %.0f -> %.0f" % [gun.zoom, wide, p.camera.fov], gun.in_scope and absf(gun.zoom - 2.75) < 0.01 and p.camera.fov < wide * 0.6)
	check("винтовка не закрывает прицел", not gun._model.visible and not gun._hands.visible)
	var before: float = p.yaw
	var move := InputEventMouseMotion.new()
	move.screen_relative = Vector2(100, 0)
	p._unhandled_input(move)
	var turned := absf(wrapf(p.yaw - before, -PI, PI))
	check("мышь в прицеле медленнее", absf(turned - deg_to_rad(0.022 * 100.0 * float(Tuning.values.sensitivity)) / 2.75) < 0.001)
	p.yaw = PI
	right_click()
	await ticks(40)
	check("второе приближение: %.1f" % gun.zoom, absf(gun.zoom - 7.0) < 0.05)
	gun.ammo = 5
	gun.pull_trigger()
	await ticks(4)
	check("в прицеле точно: %.1f мм" % (gun.fx.last_hit.distance_to(Vector3(0, 1.6, 32)) * 1000.0), gun.fx.last_hit.distance_to(Vector3(0, 1.6, 32)) < 0.01)
	await ticks(60)
	check("передёргивает затвор без прицела", not gun.in_scope and gun._bolt()[0] > 0.5)
	gun.pull_trigger()
	await ticks(10)
	check("пока затвор открыт, не стреляет", gun.ammo == 4)
	await ticks(110)
	check("прицел вернулся сам", gun.in_scope and absf(gun.zoom - 7.0) < 0.05)
	right_click()
	await ticks(20)
	check("третий щелчок убирает прицел", not gun.in_scope and gun.zoom == 1.0 and gun._model.visible)
	right_click()
	await ticks(30)
	gun.start_reload()
	await ticks(10)
	check("при перезарядке прицел убран", gun.reloading and not gun.in_scope)
	await ticks(340)
	check("после перезарядки 5, прицел сам не лезет", gun.ammo == 5 and not gun.in_scope)
	right_click()
	await ticks(30)
	press_key(KEY_1)
	await ticks(60)
	check("смена ствола убирает прицел", gun.index == 0 and gun.zoom == 1.0 and gun._model.visible and gun._hands.visible)
	press_key(KEY_8)
	await ticks(60)
	right_click()
	await ticks(30)
	p.take_damage(1000.0, Vector3.ZERO)
	await ticks(30)
	check("смерть убирает прицел", not gun.in_scope and is_equal_approx(p.camera.fov, wide))


## Коллиматоры АК-47 и М-4: ствол остаётся в руках, стекло против глаза, пули кучнее.
func case_red_dot() -> void:
	var gun: Node3D = p.weapon
	place(Vector3(0, 0.05, 26))
	p.yaw = PI
	await ticks(30)
	var wide: float = p.camera.fov
	for k: Key in [KEY_6, KEY_7]:
		press_key(k)
		await ticks(60)
		var title: String = gun.spec.name
		right_click()
		await ticks(40)
		var glass: Vector3 = gun.transform * gun._model.sight
		check("%s: в прицеле, обзор %.0f -> %.0f" % [title, wide, p.camera.fov], gun.in_scope and absf(gun.zoom - 1.3) < 0.01 and p.camera.fov < wide)
		check("%s: ствол и руки на виду" % title, gun._model.visible and gun._hands.visible)
		check("%s: стекло против глаза, мимо на %.1f мм" % [title, Vector2(glass.x, glass.y).length() * 1000.0], Vector2(glass.x, glass.y).length() < 0.001)
		# Очередь: марка (центр экрана) не должна уходить за край стекла.
		Input.action_press("fire")
		gun.trigger_held = true
		var off := 0.0
		for i in 120:
			await ticks(1)
			glass = gun.transform * gun._model.sight
			off = maxf(off, Vector2(glass.x, glass.y).length())
		Input.action_release("fire")
		check("%s: в очереди стекло уходит на %.1f мм" % [title, off * 1000.0], gun.ammo < 25 and off < 0.012)
		await ticks(60)
		right_click()
		await ticks(40)
		check("%s: второй щелчок убирает" % title, not gun.in_scope and gun.zoom == 1.0 and is_equal_approx(p.camera.fov, wide))
		right_click()
		await ticks(40)
		gun.start_reload()
		await ticks(30)
		check("%s: при перезарядке прицел убран" % title, gun.reloading and not gun.in_scope and gun.zoom == 1.0)
		await ticks(300)
		right_click()
		await ticks(40)
	press_key(KEY_1)
	await ticks(60)
	check("смена ствола убирает прицел", gun.index == 0 and not gun.in_scope and gun.zoom == 1.0)
	press_key(KEY_6)
	await ticks(60)
	right_click()
	await ticks(40)
	p.take_damage(1000.0, Vector3.ZERO)
	await ticks(30)
	check("смерть убирает прицел", not gun.in_scope and is_equal_approx(p.camera.fov, wide))


func right_click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	p.weapon._unhandled_input(ev)


func press_key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.pressed = true
	p.weapon._unhandled_input(ev)


func wheel(b: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = true
	p.weapon._unhandled_input(ev)


func aim_and_fire(at: Vector3) -> void:
	await ticks(60)
	var to: Vector3 = at - (p.global_position + Vector3.UP * p.eye_height())
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await ticks(2)
	p.weapon.pull_trigger()
	await ticks(3)


func case_enemy_sight() -> void:
	# Игрок за стенкой (x от 10 до 13, z от 0 до 0.6), враг по другую сторону.
	place(Vector3(12.4, 0.05, 1.4))
	var g: Node3D = director.spawn_at(Vector3(12.4, 0.05, -11))
	g._yaw = PI
	g._wait = 999.0
	await ticks(120)
	check("сквозь стену не видит", not g.sees and g.state == g.State.IDLE)
	place(Vector3(13.45, 0.05, 1.4))
	p.yaw = 0.0
	await ticks(60)
	var body_seen: bool = g.sees
	check("вышел из-за стенки: видит", body_seen and g.state != g.State.IDLE)
	g.queue_free()
	# За спиной: не видит, но слышит выстрел.
	place(Vector3(0, 0.05, 26))
	g = director.spawn_at(Vector3(2, 0.05, 16))
	g._yaw = 0.0
	g._wait = 999.0
	await ticks(90)
	check("спиной не видит", g.state == g.State.IDLE)
	p.weapon.pull_trigger()
	await ticks(30)
	check("услышал выстрел", g.state != g.State.IDLE)


func case_enemy_lean() -> void:
	# Тело за укрытием, торчит только голова: враг видит её и может в неё попасть.
	place(Vector3(12.45, 0.05, 1.4))
	var g: Node3D = director.spawn_at(Vector3(12.9, 0.05, -11))
	g.set_physics_process(false)
	await ticks(20)
	check("без наклона скрыт", not g._can_see())
	hold("lean_right")
	await ticks(60)
	g._yaw = PI
	check("голова с наклоном видна", g._can_see() and g._aim.distance_to(p.head_point()) < 0.01)
	var bolt: Node3D = g.Bolt.new()
	bolt.player = p
	director.add_child(bolt)
	var from: Vector3 = g.global_position + Vector3.UP * 1.7
	bolt.launch(from, (p.head_point() - from).normalized())
	await ticks(120)
	check("попал в торчащую голову: здоровье %.0f" % p.health, p.health == 90.0)


func case_enemy_chase() -> void:
	# Со второго этажа по лестнице, вокруг ямы, через всю комнату.
	place(Vector3(0, 0.05, 20))
	p.health = 1e9
	var g: Node3D = director.spawn_at(Vector3(-20, 3.05, -28))
	await ticks(10)
	g.state = g.State.HUNT
	g._lost_for = 0.0
	var best := INF
	var low := INF
	for i in 1500:
		g._lost_for = minf(g._lost_for, 3.0)
		await ticks(1)
		low = minf(low, g.global_position.y)
		best = minf(best, g.global_position.distance_to(p.global_position))
		if best < 15.5:
			break
	check("дошёл: ближе %.1f м" % best, best < 15.5)
	check("в яму не упал: %.2f" % low, low > -0.3)
	# Наверх по лестнице тоже умеет.
	g.queue_free()
	place(Vector3(-22, 3.05, -29))
	g = director.spawn_at(Vector3(-19, 0.05, -6))
	await ticks(10)
	g.state = g.State.HUNT
	var top := 0.0
	for i in 1500:
		g._lost_for = minf(g._lost_for, 3.0)
		g.state = g.State.HUNT # не отвлекаться на бой, проверяем дорогу
		await ticks(1)
		top = maxf(top, g.global_position.y)
		if top > 2.95:
			break
	check("поднялся по лестнице: %.2f" % top, top > 2.9)


func case_enemy_fight() -> void:
	# Стоячий игрок погибает, бегущий вбок получает заметно меньше.
	var lost := {}
	for mode: String in ["stand", "strafe"]:
		drop_all()
		place(Vector3(0, 0.05, 28))
		p.health = 1000.0
		var g: Node3D = director.spawn_at(Vector3(0, 0.05, 17))
		g.sees = true
		g.alert()
		var dir := 1
		for i in 1200:
			if mode == "strafe":
				if p.global_position.x > 3.5:
					dir = -1
				elif p.global_position.x < -3.5:
					dir = 1
				hold("right" if dir > 0 else "left")
				Input.action_release("left" if dir > 0 else "right")
			await ticks(1)
		lost[mode] = 1000.0 - p.health
		g.queue_free()
		await ticks(10)
	check("за 10 с урон стоячему %.0f, бегущему %.0f" % [lost.stand, lost.strafe], lost.stand >= 60.0 and lost.strafe < lost.stand * 0.6)
	drop_all()
	# С открытым меню не стреляет.
	place(Vector3(0, 0.05, 28))
	p.health = 100.0
	p.mouse_look = false
	var calm: Node3D = director.spawn_at(Vector3(0, 0.05, 17))
	calm.alert()
	await ticks(400)
	check("при открытом меню не стреляет", p.health == 100.0)
	p.mouse_look = true


func case_enemy_posture() -> void:
	# Настоящий бой: корпус не складывается, ствол смотрит на игрока, зоны попаданий сидят на теле.
	place(Vector3(0, 0.05, 28))
	p.health = 1e9
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 17))
	g.alert()
	var body: Node3D = g._body
	var low := INF
	var off := 0.0
	var aim_off := 0.0
	var shin := 0.0
	for i in 900:
		await ticks(1)
		if i % 90 == 0:
			g.hit_part(g.parts.shin_l if i % 180 == 0 else g.parts.chest, 0.01, g.parts.chest.global_position, Vector3(0, 0, -1))
		low = minf(low, g.parts.head.global_position.y - g.global_position.y)
		var knee: Vector3 = body.skeleton.global_transform * body.skeleton.get_bone_global_pose(body.skeleton.find_bone("calf_l")).origin
		var ankle: Vector3 = body.skeleton.global_transform * body.skeleton.get_bone_global_pose(body.skeleton.find_bone("foot_l")).origin
		off = maxf(off, g.parts.shin_l.global_position.distance_to((knee + ankle) * 0.5))
		shin = maxf(shin, absf(knee.distance_to(ankle) - 0.4296))
		if g.state == g.State.FIGHT and g.sees and body._raise == 1.0 and body._kick == 0.0 and i % 90 > 60:
			aim_off = maxf(aim_off, rad_to_deg((-body.gun.global_basis.z).angle_to(g._aim - body.gun.global_position)))
	check("голова не ниже %.2f м" % low, low > 1.35)
	check("зона голени на голени: %.3f м, кость не тянется: %.3f м" % [off, shin], off < 0.06 and shin < 0.01)
	check("ствол на цели: ошибка до %.1f°" % aim_off, aim_off < 6.0)


func case_enemy_smooth() -> void:
	# Игрок мечется за укрытие и обратно: ни ноги, ни руки врага не должны дёргаться рывком.
	p.health = 1e9
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 15))
	g._yaw = PI
	var body: Node3D = g._body
	var legs := 0.0
	var hand := 0.0
	var was_twist := 0.0
	var was := Vector3.INF
	for i in 1800:
		if i % 150 == 0:
			place([Vector3(0, 0.05, 28), Vector3(-7, 0.05, 2.5), Vector3(8, 0.05, 26), Vector3(-13.5, 0.05, 22)][(i / 150) % 4])
		await ticks(1)
		var at: Vector3 = body.skeleton.get_bone_global_pose(body._bones.hand_r).origin
		if i > 60:
			legs = maxf(legs, absf(wrapf(body.twist - was_twist, -PI, PI)) * 120.0)
			hand = maxf(hand, at.distance_to(was) * 120.0)
		was_twist = body.twist
		was = at
	check("ноги поворачиваются до %.0f рад/с, кисть до %.1f м/с" % [legs, hand], legs < 19.5 and hand < 18.0) # отдача сама даёт около 13


func case_fps_entry() -> void:
	# Число в меню набирается руками. Файл настроек не трогаем.
	var menu: CanvasLayer = p.get_parent().get_node("Menu")
	check("стандартно %.0f" % Tuning.values.max_fps, Tuning.values.max_fps == 88.0 and Engine.max_fps == 88)
	menu.set_open(true)
	await ticks(3)
	var s: Control = menu._sliders.max_fps
	s.drag_ended.disconnect(Tuning.save)
	for row: Array in [["72", 72.0], ["144", 144.0], ["5", 30.0], ["9999", 500.0], ["", 500.0], ["абв", 500.0], ["88", 88.0]]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = Vector2(s.size.x - 50, 12)
		s._gui_input(click)
		check("поле открылось", s._edit.visible and s._edit.has_focus())
		s._edit.text = row[0]
		s._edit.text_submitted.emit(row[0])
		await ticks(2)
		check("набрал «%s»: стало %.0f" % [row[0], Tuning.values.max_fps], Tuning.values.max_fps == row[1] and Engine.max_fps == int(row[1]) and not s._edit.visible)


func case_enemy_feet() -> void:
	# Ступня, которая стоит на полу, не должна ехать.
	place(Vector3(0, 0.05, 28))
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 10))
	g.set_physics_process(false)
	var body: Node3D = g._body
	var sk: Skeleton3D = body.skeleton
	for row: Array in [["шаг", Vector3(0, 0, -1.8)], ["бой вперёд", Vector3(0, 0, -3.8)], ["бег", Vector3(0, 0, -5.5)],
			["стрейф влево", Vector3(-3.8, 0, 0)], ["стрейф вправо", Vector3(3.8, 0, 0)], ["назад", Vector3(0, 0, 3.8)], ["под огнём вбок", Vector3(1.33, 0, 0)]]:
		var v: Vector3 = row[1]
		var slip := 0.0
		var n := 0
		var was := {}
		g.global_position = Vector3(0, 0.05, 10)
		var floor_y := INF
		var log := []
		for i in 360:
			await ticks(1)
			g.global_position += v / 120.0
			body.pose(1.0 / 120.0, v, 0.0, g.global_position + Vector3(0, 1.4, -8), 0.0)
			if i < 120:
				continue
			for s: String in ["ball_l", "ball_r"]:
				var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(s)).origin
				floor_y = minf(floor_y, at.y)
				if was.has(s):
					log.append([maxf(at.y, was[s].y), Vector2(at.x - was[s].x, at.z - was[s].z).length() * 120.0])
				was[s] = at
		for e: Array in log:
			if e[0] < floor_y + 0.02:
				slip += e[1]
				n += 1
		slip /= maxi(n, 1)
		check("%s: опорная ступня едет %.2f м/с при ходе %.1f (кадров опоры %d)" % [row[0], slip, v.length(), n], slip < 0.12 and n > 20)


func case_enemy_damage() -> void:
	# Враг дерётся: где бы ни были его руки, пуля в грудь снимает 25, в голову 100.
	place(Vector3(0, 0.05, 26))
	p.health = 1e9
	Tuning.values.pistol_spread = 0.0
	Tuning.values.pistol_recoil = 0.0
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 18))
	g.health = 1000.0
	g.alert()
	var took := {"chest": [], "head": []}
	for i in 12:
		g.set_physics_process(true)
		await ticks(70 + i * 7)
		g.set_physics_process(false)
		p.weapon.ammo = 15
		var key := "chest" if i % 2 == 0 else "head"
		var was: float = g.health
		await aim_and_fire(g.parts[key].global_position)
		took[key].append(roundi(was - g.health))
	check("в грудь: %s" % [took.chest], took.chest.all(func(v: int) -> bool: return v == 25))
	check("в голову: %s" % [took.head], took.head.all(func(v: int) -> bool: return v == 100))


func case_enemy_ragdoll() -> void:
	# Убитый на бегу падает целым: суставы держат, сквозь пол не проваливается, успокаивается.
	place(Vector3(0, 0.05, 28))
	for spot: Vector3 in [Vector3(0, 0.05, 17), Vector3(-19, 2.0, -14.2)]: # ровный пол и лестница
		for hit: String in ["head", "chest", "shin_r"]:
			var g: Node3D = director.spawn_at(spot)
			await ticks(20)
			g.velocity = Vector3(3, 0, 2)
			g.hit_part(g.parts[hit], 1000.0, g.parts[hit].global_position, Vector3(0.6, 0, -0.8))
			var gap := 0.0
			var fast := 0.0
			for i in 480:
				await ticks(1)
				for pair: Array in g._body.CONES + g._body.HINGES:
					var a: Transform3D = g.parts[pair[0]].global_transform * g._body._rest_frame(pair[0], Transform3D(Basis(), joint_at(g, pair[0])))
					var b: Transform3D = g.parts[pair[1]].global_transform * g._body._rest_frame(pair[1], Transform3D(Basis(), joint_at(g, pair[0])))
					gap = maxf(gap, a.origin.distance_to(b.origin))
			var top := 0.0
			var low := INF
			for part: RigidBody3D in g.parts.values():
				fast = maxf(fast, part.linear_velocity.length())
				top = maxf(top, part.global_position.y - spot.y)
				low = minf(low, part.global_position.y)
			# На лестнице нога может соскользнуть со ступеньки позже: ждём, но не дольше, чем лежит тело.
			var calm := 0
			for i in 400:
				if fast < 0.3:
					calm += 1
				else:
					calm = 0
				if calm > 40:
					break
				await ticks(1)
				fast = 0.0
				for part: RigidBody3D in g.parts.values():
					fast = maxf(fast, part.linear_velocity.length())
			if calm <= 40:
				for k: String in g.parts:
					print("    ", k, " ", g.parts[k].linear_velocity, " ", g.parts[k].global_position)
			check("%s: зазор в суставах %.3f м, выше всего %.2f, ниже всего %.2f, скорость %.2f" % [hit, gap, top, low, fast],
				gap < 0.06 and top < 0.8 and low > 0.0 and calm > 40)
			g.queue_free()


func joint_at(g: Node3D, part_name: String) -> Vector3:
	return g._body.skeleton.get_bone_global_rest(g._body._rests[part_name][0]).origin


func case_enemy_kill() -> void:
	place(Vector3(0, 0.05, 28))
	Tuning.values.pistol_spread = 0.0
	var kinds: Array[String] = []
	p.weapon.target_hit.connect(func(k: String) -> void: kinds.append(k))
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 22))
	g.set_physics_process(false)
	await ticks(5)
	for i in 5:
		await aim_and_fire(g.parts.chest.global_position)
	check("в грудь: %s" % [kinds], not g.alive and kinds.size() == 5 and kinds[-1] == "kill")
	check("убийство засчитано", director.kills == 1)
	hold("forward")
	await ticks(120)
	drop_all()
	check("тело не мешает пройти: z %.1f" % p.global_position.z, p.global_position.z < 21.0)
	place(Vector3(0, 0.05, 28))
	kinds.clear()
	g = director.spawn_at(Vector3(0, 0.05, 22))
	g.set_physics_process(false)
	await ticks(5)
	await aim_and_fire(g.parts.shin_l.global_position)
	check("в ногу: здоровье %.0f, ждём 105" % g.health, absf(g.health - 105.0) < 0.1)
	check("дырок в воздухе нет: %d" % p.weapon.fx.hole_count, p.weapon.fx.hole_count == 0)
	kinds.clear()
	for i in 2:
		await aim_and_fire(g.parts.head.global_position)
	check("в голову: %s" % [kinds], kinds == (["head", "kill"] as Array[String]))
	# Режиссёр: сам выпускает и заменяет, лишних убирает.
	Tuning.values.enemies = 3.0
	director.manual = false
	director._delay = 0.0
	place(Vector3(0, 0.05, 26))
	p.health = 1e9
	await ticks(400)
	check("врагов %d из 3" % director.living().size(), director.living().size() == 3)
	Tuning.values.enemies = 0.0
	await ticks(20)
	check("ноль в меню убирает всех", director.living().is_empty())


func case_player_death() -> void:
	place(Vector3(-13.5, 0.05, 9))
	p.take_damage(50.0, Vector3.ZERO)
	check("здоровье %.0f" % p.health, p.health == 50.0)
	place(Vector3(-13.5, 0.05, 12))
	await ticks(5)
	check("аптечка: %.0f" % p.health, p.health == 85.0)
	p.take_damage(5.0, Vector3.ZERO)
	await ticks(30)
	check("второй раз сразу не лечит", p.health == 80.0)
	p.weapon.ammo = 3
	p.take_damage(200.0, Vector3.ZERO)
	check("умер", p.dead and p.health == 0.0)
	hold("forward")
	hold("jump")
	await ticks(60)
	check("мёртвый не бегает", p.horizontal_speed() < 0.5 and p.is_on_floor())
	drop_all()
	await ticks(220)
	check("ожил на старте", not p.dead and p.health == 100.0 and p.weapon.ammo == 15 and p.global_position.distance_to(Vector3(0, 0, 26)) < 0.2)


func case_optimus() -> void:
	# Другая внешность и характеристики, но бой, попадания и падение общие со стрелком.
	place(Vector3(0, 0.05, 27))
	var gunner: Node3D = director.spawn_at(Vector3(-20, 0.05, -4))
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 14), 1)
	g._yaw = PI
	var shots := [0]
	g.shot.connect(func(_from: Vector3, _dir: Vector3) -> void: shots[0] += 1)
	check("модели разные", g._body._mesh.mesh != gunner._body._mesh.mesh)
	check("здоровье %.0f и %.0f" % [g.health, gunner.health], g.health == 160.0 and gunner.health == 120.0)
	p.health = 1e9
	await ticks(600)
	check("стрелял %d раз, ранил на %.0f" % [shots[0], 1e9 - p.health], shots[0] >= 2 and p.health < 1e9)
	check("в голову", g.parts.head.take_hit(5.0, g.parts.head.global_position, Vector3.FORWARD) == "head")
	check("убит", g.parts.chest.take_hit(500.0, g.parts.chest.global_position, Vector3.FORWARD) == "kill" and g.dead)
	await ticks(240)
	check("упал: таз на высоте %.2f" % g.parts.pelvis.global_position.y, g.parts.pelvis.global_position.y < 0.5)


func case_spetsnaz() -> void:
	place(Vector3(0, 0.05, 27))
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 14), 2)
	g._yaw = PI
	var shots := [0]
	g.shot.connect(func(_from: Vector3, _dir: Vector3) -> void: shots[0] += 1)
	check("своя модель, здоровье %.0f" % g.health, "spetsnaz" in g._body.MODELS[g.kind].resource_path and g.health == 130.0)
	p.health = 1e9
	await ticks(600)
	check("стрелял %d раз, ранил на %.0f" % [shots[0], 1e9 - p.health], shots[0] >= 4 and p.health < 1e9)
	check("в голову", g.parts.head.take_hit(5.0, g.parts.head.global_position, Vector3.FORWARD) == "head")
	check("убит", g.parts.chest.take_hit(500.0, g.parts.chest.global_position, Vector3.FORWARD) == "kill" and g.dead)
	await ticks(240)
	check("упал: таз на высоте %.2f" % g.parts.pelvis.global_position.y, g.parts.pelvis.global_position.y < 0.5)


func case_girls() -> void:
	var looks := [[Body.Kind.KIBORG_BLACK, "kiborg", 100.0], [Body.Kind.KIBORG_WHITE, "kiborg", 145.0], [Body.Kind.COWGIRL, "cowgirl", 115.0]]
	for row: Array in looks:
		place(Vector3(0, 0.05, 27))
		var g: Node3D = director.spawn_at(Vector3(0, 0.05, 14), row[0])
		g._yaw = PI
		var shots := [0]
		g.shot.connect(func(_from: Vector3, _dir: Vector3) -> void: shots[0] += 1)
		check("%s: своя модель, здоровье %.0f" % [Body.LOOKS[row[0]][0], g.health], row[1] in g._body.MODELS[g.kind].resource_path and g.health == row[2])
		p.health = 1e9
		await ticks(600)
		check("стрелял %d раз, ранил на %.0f" % [shots[0], 1e9 - p.health], shots[0] >= 2 and p.health < 1e9)
		check("в голову", g.parts.head.take_hit(5.0, g.parts.head.global_position, Vector3.FORWARD) == "head")
		check("убит", g.parts.chest.take_hit(500.0, g.parts.chest.global_position, Vector3.FORWARD) == "kill" and g.dead)
		await ticks(240)
		check("упала: таз на высоте %.2f" % g.parts.pelvis.global_position.y, g.parts.pelvis.global_position.y < 0.5)


func case_dm_score() -> void:
	# Счёт, возвращение ботов, пауза и конец по счёту.
	var dm: Node = p.get_parent().get_node("Deathmatch")
	var hud: CanvasLayer = p.get_parent().get_node("MatchHud")
	var menu: CanvasLayer = p.get_parent().get_node("Menu")
	Rules.frags = 3
	dm.left = 600.0
	await ticks(200)
	check("бойцов %d, ботов живых %d из 4" % [dm.fighters.size(), director.living().size()], dm.fighters.size() == 5 and director.living().size() == 4)
	var kinds: Array = director.living().map(func(g: Node3D) -> int: return g.kind)
	check("все три внешности в матче: %s" % [kinds], 0 in kinds and 1 in kinds and 2 in kinds)
	var bots: Array = dm.fighters.slice(1)
	bots[0].node.parts.chest.take_hit(500.0, Vector3.ZERO, Vector3.FORWARD)
	check("за бота очко игроку", dm.fighters[0].kills == 1 and bots[0].deaths == 1)
	bots[1].node.parts.chest.take_hit(500.0, Vector3.ZERO, Vector3.FORWARD, bots[2].node)
	check("бот за бота", bots[2].kills == 1 and bots[1].deaths == 1 and dm.fighters[0].kills == 1)
	var deaths: int = dm.fighters[0].deaths
	p.health = 1.0
	p.take_damage(10.0, Vector3.ZERO, bots[2].node)
	check("бот за игрока", bots[2].kills == 2 and dm.fighters[0].deaths == deaths + 1)
	menu.set_open(true)
	var left: float = dm.left
	for i in 60:
		await get_tree().process_frame
	check("меню останавливает матч", get_tree().paused and dm.left == left)
	menu.set_open(false)
	for f: RefCounted in bots:
		if is_instance_valid(f.node):
			f.node._next_burst = 99.0 # чтобы счёт до конца проверки не менялся
	bots[3].node.parts.head.take_hit(500.0, Vector3.ZERO, Vector3.FORWARD, bots[2].node)
	await get_tree().process_frame
	check("конец при счёте 3: поражение", dm.over and get_tree().paused and hud._table.visible and dm.result() == -1 and hud._again.visible)
	menu._input(_key(KEY_ESCAPE))
	check("после конца Esc ничего не открывает", not menu._plate.visible)


func case_dm_time() -> void:
	# Без убийств, время вышло: ничья. Убитые возвращаются, игрок выходит не под носом у ботов.
	var dm: Node = p.get_parent().get_node("Deathmatch")
	Rules.frags = 50
	await ticks(200)
	var f: RefCounted = dm.fighters[1]
	var old: Node3D = f.node
	old.parts.chest.take_hit(500.0, Vector3.ZERO, Vector3.FORWARD)
	await ticks(400)
	check("убитый вернулся", f.node != old and f.node.alive)
	var worst := INF
	var open := INF
	for i in 40:
		p.respawn()
		var from := p.global_position + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(from, from + Basis(Vector3.UP, p.yaw) * Vector3.FORWARD * 60.0, 1)
		q.exclude = [p.get_rid()]
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			open = minf(open, from.distance_to(hit.position))
		for g: Node3D in director.living():
			worst = minf(worst, g.global_position.distance_to(p.global_position))
		await ticks(5)
	check("при появлении видно на %.1f м" % open, open > 10.0)
	check("ближайший бот при появлении: %.1f м" % worst, worst > 6.0)
	for one: RefCounted in dm.fighters:
		one.kills = 2
	dm.left = 0.05
	for i in 30:
		await get_tree().process_frame
	check("время вышло: ничья", dm.over and dm.result() == 0 and dm.left == 0.0)


func case_dm_bots() -> void:
	# Боты сами находят и убивают друг друга, игрок в стороне и мёртв.
	var dm: Node = p.get_parent().get_node("Deathmatch")
	Rules.frags = 50
	dm.left = 600.0
	p.dead = true
	var far := {}
	for i in 14400:
		p._dead_time = 0.0
		await ticks(1)
		if i % 60 == 0:
			for f: RefCounted in dm.fighters.slice(1):
				if is_instance_valid(f.node) and f.node.alive:
					var cell := Vector2i(int(f.node.global_position.x / 12.0), int(f.node.global_position.z / 12.0))
					far[cell] = true
	var kills := 0
	var idle := 0
	for f: RefCounted in dm.fighters.slice(1):
		kills += f.kills
		idle += int(f.kills + f.deaths == 0)
	check("за 2 минуты убийств между ботами %d, не участвовал: %d, обошли участков %d" % [kills, idle, far.size()], kills >= 4 and idle <= 1 and far.size() >= 8)


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func case_walls() -> void:
	# Предельная скорость во все стены и потолок: никуда не проваливаемся.
	for i in 16:
		place(Vector3(0, 0.05, 20))
		p.yaw = TAU * i / 16.0
		p.velocity = Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -40) + Vector3.UP * 30.0
		await ticks(90)
		var q := p.global_position
		var inside := absf(q.x) < 24.0 and absf(q.z) < 32.0 and q.y > -14.1 and q.y < 14.0 # через проём можно в нижний ангар
		if not inside:
			check("вылетел из комнаты: %s" % q, false)
	check("16 ударов в стены на 40 м/с", ok)


## Кто, где и как громко ступает.
func case_steps() -> void:
	var log := []
	p.get_node("Steps").made.connect(func(kind: String, surface: String, db: float) -> void: log.append([kind, surface, db]))
	var count := func(kind: String) -> int: return log.filter(func(r: Array) -> bool: return r[0] == kind).size()
	place(Vector3(0, 0.05, 28))
	await ticks(30)
	log.clear()
	await ticks(60)
	check("стоит: звуков %d" % log.size(), log.is_empty())
	hold("forward")
	await ticks(240)
	var run_db: float = log[-1][2] if log else 0.0
	check("2 с бега: шагов %d, пол %s" % [count.call("step"), log[-1][1] if log else ""], count.call("step") in range(7, 10) and log[-1][1] == "deck")
	drop_all()
	place(Vector3(0, 0.05, 28))
	hold("crouch")
	hold("forward")
	await ticks(60)
	log.clear()
	await ticks(180)
	check("крадётся: шагов %d, тише на %.0f дБ" % [count.call("step"), run_db - log[-1][2] if log else 0.0], log.size() > 1 and run_db - log[-1][2] > 12.0)
	drop_all()
	await ticks(60)
	log.clear()
	hold("jump")
	await ticks(5)
	drop_all()
	await ticks(120)
	check("прыжок: отрывов %d, приземлений %d" % [count.call("jump"), count.call("land")], count.call("jump") == 1 and count.call("land") == 1)
	for row: Array in [[Vector3(19, 4.6, -24), "container"], [Vector3(-22.5, -13.4, -8.5), "grate"], [Vector3(11.5, 2.4, 19), "crate"]]:
		place(row[0])
		log.clear()
		await ticks(90)
		check("упал на %s: %s" % [row[1], log], log.size() == 1 and log[0][0] == "land" and log[0][1] == row[1])
	# Бот: звук на каждое касание ступни, а не по таймеру.
	place(Vector3(0, 0.05, 28))
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 10))
	var far := []
	g.get_node("Steps").made.connect(func(kind: String, _s: String, _db: float) -> void: far.append([kind, g._body.phase]))
	p.health = 1e9
	var way := 0.0
	var was := g.global_position
	for i in 600:
		await ticks(1)
		way += Vector2(g.global_position.x - was.x, g.global_position.z - was.z).length()
		was = g.global_position
	check("бот прошёл %.0f м, шагов %d" % [way, far.size()], way > 5.0 and far.size() > way / 3.0 and far.size() < way / 0.55 + 4.0)


## Стена глушит звук, открытое место и низкое укрытие нет.
func case_sound_walls() -> void:
	const Sound = preload("res://core/sound.gd")
	var a := AudioStreamPlayer3D.new()
	add_child(a)
	place(Vector3(0, 0.05, -10 + 6.5))
	for row: Array in [[Vector3(0, 0.1, 5), false, "открыто"], [Vector3(0, 0.1, -28), true, "за контейнером"], [Vector3(-13.5, 0.1, 17.5), true, "в лазе"]]:
		a.global_position = row[0]
		await ticks(3)
		check("%s: глухо %s" % [row[2], Sound.blocked(a)], Sound.blocked(a) == row[1])


## Пуля звучит тем, во что попала, а свистит только мимо уха.
func case_bullet_sounds() -> void:
	var fx: Node3D = p.weapon.fx
	for row: Array in [[Vector3(0, 1, 32), Vector3.FORWARD, "deck"], [Vector3(19.5, 1, 5), Vector3.FORWARD, "container"], [Vector3(11.5, 1, 21), Vector3.BACK, "crate"], [Vector3(-22.5, -14, -8.5), Vector3.UP, "grate"]]:
		seed(3) # без случайного рикошета
		fx.impact(row[0], row[1])
		check("попал в %s: %s" % [row[2], fx.last_knock], fx.last_knock == row[2])
	place(Vector3(0, 0.05, 20))
	await ticks(5)
	fx.pass_by(Vector3(1, 1.6, 0), Vector3(1, 1.6, 31))
	check("мимо уха: свист", fx.whizzes == 1)
	fx.pass_by(Vector3(8, 1.6, 0), Vector3(8, 1.6, 31))
	fx.pass_by(Vector3(0, 1.6, 0), Vector3(0, 1.6, 10))
	check("далеко или не долетела: тихо", fx.whizzes == 1)
	var g: Node3D = director.spawn_at(Vector3(0, 0.05, 14))
	await ticks(5)
	p.yaw = 0.0
	var to: Vector3 = g.parts.chest.global_position - p.camera.global_position
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await ticks(3)
	p.weapon.pull_trigger()
	await ticks(3)
	check("попал в бойца: " + fx.last_knock, fx.last_knock == "body")


## Накопленное за загрузку карты разбирается раньше свежего: иначе старый список игроков затрёт новый.
func case_net_order() -> void:
	const Link = preload("res://net/link.gd")
	var a := Link.new()
	var b := Link.new()
	check("порт открыт", a.host(9894) == OK and b.join("127.0.0.1:9894") == OK)
	var who := []
	var got := []
	a.joined.connect(func(w: Array) -> void: who.append(w))
	b.message.connect(func(_w: Array, _op: int, data: PackedByteArray) -> void: got.append(bytes_to_var(data)))
	var pump := func(times: int, both: bool) -> void:
		for i in times:
			a.poll()
			if both:
				b.poll()
			OS.delay_msec(2)
	pump.call(200, true)
	check("связь есть", who.size() == 1 and b.connected())
	b.hold = true
	a.send(who[0], Link.ROSTER, 1)
	pump.call(50, true) # меню успело забрать первое
	a.send(who[0], Link.ROSTER, 2)
	pump.call(50, false) # карта грузится, второе ждёт в сокете
	b.hold = false
	b.poll()
	check("порядок после загрузки %s" % [got], got == [1, 2])
	a.close()
	b.close()


func case_net_look() -> void:
	# Вид бойца едет в одном байте с флагами и не путается с ними.
	var rows := []
	for kind in 16:
		rows.append({id = kind + 1, life = 1, flags = kind ^ 15, kind = kind, pos = Vector3.ONE, vel = Vector3.ZERO, yaw = 0.0, charge = 0.0, aim = Vector3.ZERO, lean = 0.0})
	var b := Pack.snap(1.0, 2.0, rows)
	var back: Dictionary = Pack.read_snap(b).rows
	check("размер строки прежний", b.size() == 13 + 34 * 16)
	check("вид и флаги целы", range(16).all(func(k: int) -> bool: return back[k + 1].kind == k and back[k + 1].flags == k ^ 15))
	check("строк с именами столько же, сколько видов и моделей", Body.LOOKS.size() == Body.Kind.size() and Body.MODELS.size() == Body.Kind.size())
	check("незнакомый вид это стрелок", [-1, Body.Kind.size(), 1 << 40, 1.0, "2", null].all(func(v: Variant) -> bool: return Body.known(v) == 0))
	check("знакомый остаётся", range(Body.Kind.size()).all(func(k: int) -> bool: return Body.known(k) == k))


func case_hero_saved() -> void:
	# Выбор хранится рядом с именем и адресом. Свой файл, чтобы не тронуть настройки игрока.
	const FILE := "user://hero_test.cfg"
	Rules.nick = "ПРОВЕРКА"
	Rules.address = "10.0.0.1:77"
	Rules.hero = 2
	Rules.save_net(FILE)
	Rules.nick = ""
	Rules.address = ""
	Rules.hero = 0
	Rules.load_net(FILE)
	check("всё вернулось: %s, %s, %d" % [Rules.nick, Rules.address, Rules.hero], Rules.nick == "ПРОВЕРКА" and Rules.address == "10.0.0.1:77" and Rules.hero == 2)
	for bad: String in ["99", "-1", "1.5", "\"спецназ\"", "[1]"]:
		Rules.hero = 2
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		f.store_string("[net]\n\nnick=\"ИМЯ\"\naddress=\"адрес\"\nhero=%s\n" % bad)
		f.close()
		Rules.load_net(FILE)
		check("hero=%s: стрелок, имя и адрес целы" % bad, Rules.hero == 0 and Rules.nick == "ИМЯ" and Rules.address == "адрес")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


## Коридор второго этажа: пройти насквозь, ворота, окна и дорога для ботов.
func case_corridor() -> void:
	var doors := get_tree().get_nodes_in_group("doors")
	var left: Node3D = doors[0]
	var right: Node3D = doors[1]
	var space := p.get_world_3d().direct_space_state
	var blocked := func(from: Vector3, to: Vector3) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()
	var through := func(x: float, y: float) -> bool: return blocked.call(Vector3(x, y, -30), Vector3(x, y, -35))
	check("пока никого нет, ворота закрыты", doors.size() == 2 and doors.all(func(d: Node) -> bool: return d.open_amount == 0.0))
	check("закрытые держат луч", through.call(-19.0, 4.5) and through.call(19.0, 5.5))
	check("окна не пропускают луч", through.call(-8.0, 5.0) and through.call(8.0, 5.0) and through.call(-5.0, 6.0))
	# Проход у стены внизу цел, и боец под мостиком ворота не открывает.
	place(Vector3(-23.5, 0.05, -31))
	p.yaw = -PI / 2
	hold("forward")
	var opened := 0.0
	for i in 110:
		await ticks(1)
		opened = maxf(opened, left.open_amount)
	drop_all()
	check("под мостиком прошёл до x %.1f, ворота не открылись" % p.global_position.x, p.global_position.x > -16.0 and opened == 0.0)
	place(Vector3(-19, 3.05, -22))
	p.yaw = 0.0
	hold("forward")
	for i in 300:
		await ticks(1)
		if p.global_position.z < -34.3:
			break
	check("с оранжевой в коридор: %s" % p.global_position, p.global_position.z < -34.0 and absf(p.global_position.y - 3.0) < 0.05)
	check("левые ворота открыты, правые нет", left.open_amount == 1.0 and right.open_amount == 0.0)
	drop_all()
	await ticks(30)
	p.yaw = -PI / 2
	hold("forward")
	for i in 600:
		await ticks(1)
		if p.global_position.x > 18.6:
			break
	drop_all()
	await ticks(30)
	check("по коридору и на площадку: %s" % p.global_position, p.global_position.x > 18.0 and p.global_position.x < 20.5 and absf(p.global_position.y - 4.0) < 0.05)
	check("левые закрылись за спиной, правые открыты", left.open_amount == 0.0 and right.open_amount == 1.0)
	p.yaw = PI
	hold("forward")
	for i in 300:
		await ticks(1)
		if p.global_position.z > -24.0:
			break
	drop_all()
	check("вышел на бирюзовую: %s" % p.global_position, p.global_position.z > -25.0 and absf(p.global_position.y - 4.0) < 0.05)
	await ticks(240)
	check("после ухода обе закрыты", left.open_amount == 0.0 and right.open_amount == 0.0 and through.call(19.0, 5.5))
	# Распрыжечная скорость: ворота успевают, удара нет.
	place(Vector3(-19, 3.05, -18))
	p.yaw = 0.0
	p.velocity = Vector3(0, 0, -20)
	var slowest := 99.0
	for i in 200:
		p.velocity.z = -20.0
		await ticks(1)
		slowest = minf(slowest, -p.get_real_velocity().z)
		if p.global_position.z < -35.0:
			break
	check("на 20 м/с влетел без удара: z %.1f, минимум %.1f" % [p.global_position.z, slowest], p.global_position.z < -35.0 and slowest > 19.0)
	# Дороги: через каждый вход свой путь, и с пола ангара тоже.
	var map := p.get_world_3d().navigation_map
	for row: Array in [[Vector3(-19, 3, -24), Vector3(-19, 3, -37), -19.0], [Vector3(19, 4, -24), Vector3(19, 4, -35), 19.0], [Vector3(0, 0, 10), Vector3(0, 3, -38), NAN]]:
		var path := NavigationServer3D.map_get_path(map, row[0], row[1], true)
		var end: Vector3 = path[-1] if not path.is_empty() else Vector3.INF
		var cross := NAN
		for i in path.size() - 1:
			if path[i].z >= -32.5 and path[i + 1].z < -32.5:
				cross = lerpf(path[i].x, path[i + 1].x, (path[i].z + 32.5) / (path[i].z - path[i + 1].z))
		var here := end.distance_to(row[1]) < 1.0 and (absf(absf(cross) - 19.0) < 1.6 if is_nan(row[2]) else absf(cross - row[2]) < 1.6)
		check("путь %s -> %s через x %.1f" % [row[0], row[1], cross], here)
	# Бот сам проходит оба входа.
	p.health = 1e9
	for row: Array in [[Vector3(-19, 3.05, -20), Vector3(-19, 3.05, -40)], [Vector3(19, 4.05, -20), Vector3(19, 3.05, -40)]]:
		place(row[1])
		var g: Node3D = director.spawn_at(row[0])
		await ticks(10)
		var deep := 0.0
		for i in 900:
			g.state = g.State.HUNT
			g._lost_for = 0.0
			await ticks(1)
			deep = minf(deep, g.global_position.z)
			if deep < -34.5:
				break
		check("бот вошёл в коридор: z %.1f" % deep, deep < -34.5)
		g.queue_free()
		await ticks(5)


## Нижний ангар: обход по краю, стены и ворота держат, дороги вниз и вверх для людей и ботов.
func case_lower_hall() -> void:
	place(Vector3(-21, -13.95, -29))
	await ticks(20)
	var low := 0.0
	var high := -99.0
	var missed := 0
	for goal: Vector2 in [Vector2(21, -29), Vector2(21, 29), Vector2(-21, 29), Vector2(-21, -29)]:
		hold("forward")
		var reached := false
		for i in 900:
			var to := goal - Vector2(p.global_position.x, p.global_position.z)
			if to.length() < 1.0:
				reached = true
				break
			p.yaw = atan2(-to.x, -to.y)
			await ticks(1)
			low = minf(low, p.global_position.y)
			high = maxf(high, p.global_position.y)
		missed += int(not reached)
		drop_all()
		await ticks(20)
	check("обошёл ангар по краю: не дошёл до %d углов, высота %.2f..%.2f" % [missed, low, high], missed == 0 and low > -14.05 and high < -13.9)
	for z: float in [-24.5, -8.5, 7.5, 23.5]:
		for dz: float in [-3.0, 0.0]:
			place(Vector3(-20, -13.95, z + dz))
			p.yaw = PI / 2
			hold("forward")
			await ticks(80)
			drop_all()
			check("ворота держат: z %.1f, x %.2f" % [z + dz, p.global_position.x], p.global_position.x > -23.5 and p.global_position.x < -23.0)
	var out := []
	for from: Vector3 in [Vector3(0, -13.95, 14), Vector3(0, -13.95, -22)]:
		for i in 16:
			place(from)
			p.yaw = TAU * i / 16.0
			p.velocity = Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -40) + Vector3.UP * 30.0
			await ticks(120)
			var q := p.global_position
			if absf(q.x) > 24.0 or absf(q.z) > 32.0 or q.y < -14.05 or q.y > -3.0:
				out.append(q)
	check("40 м/с в стены и потолок: вылетов %s" % [out], out.is_empty())
	var map := p.get_world_3d().navigation_map
	for row: Array in [[Vector3(15, 0, -8.5), Vector3(-20, -14, -8.5)], [Vector3(-20, -14, -8.5), Vector3(15, 0, -8.5)], [Vector3(0, 0, 20), Vector3(10, -14, 20)], [Vector3(-10, -14, -20), Vector3(-19, 3, -24)]]:
		var path := NavigationServer3D.map_get_path(map, row[0], row[1], true)
		check("путь %s -> %s: точек %d" % [row[0], row[1], path.size()], path.size() > 1 and path[0].distance_to(row[0]) < 1.0 and path[-1].distance_to(row[1]) < 1.0)
	var hidden := 0
	seed(5)
	for i in 3000:
		var q := NavigationServer3D.map_get_random_point(map, 1, true)
		hidden += int(q.y < -13.0 and q.x > -13.0 and q.x < 11.5 and q.z > -12.5 and q.z < -4.5)
	check("внутри рампы мест для ботов нет: %d" % hidden, hidden == 0)
	p.health = 1e9
	for row: Array in [["спустился", Vector3(15, 0.05, -8.5), Vector3(10, -13.95, 20), -13.8, -1.0], ["поднялся с юга", Vector3(10, -13.95, 20), Vector3(0, 0.05, 20), -0.1, 1.0], ["поднялся с севера", Vector3(10, -13.95, -24), Vector3(0, 0.05, -18), -0.1, 1.0], ["поднялся от ворот", Vector3(-20, -13.95, 2), Vector3(0, 0.05, 20), -0.1, 1.0]]:
		place(row[2])
		var g: Node3D = director.spawn_at(row[1])
		await ticks(10)
		var done := false
		var y := 0.0
		for i in 3600: # снизу наверх в обход рампы метров сто
			g.state = g.State.HUNT
			g._lost_for = 0.0
			await ticks(1)
			y = g.global_position.y
			done = (y - row[3]) * row[4] > 0.0
			if done:
				break
		check("бот %s: %.2f" % [row[0], y], done)
		g.queue_free()
		await ticks(5)


func place(pos: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func hold(action: String) -> void:
	Input.action_press(action)


func drop_all() -> void:
	for a: String in ["forward", "back", "left", "right", "jump", "crouch", "lean_left", "lean_right"]:
		Input.action_release(a)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func check(what: String, good: bool) -> void:
	print("  %s %s" % ["ok  " if good else "FAIL", what])
	ok = ok and good
