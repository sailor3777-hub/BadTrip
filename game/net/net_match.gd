extends "res://core/deathmatch.gd"
## Матч на сервере. Мест всегда одно и то же число: свободные занимают боты, вошедший человек
## сменяет бота с худшим счётом, на место ушедшего встаёт новый бот.
## Клиент сам ведёт своё тело, сервер проверяет скорость и стены. Попадания, здоровье и счёт только здесь.

signal log_line(text: String)
signal roster_changed

const Link = preload("res://net/link.gd")
const Pack = preload("res://net/pack.gd")
const Avatar = preload("res://net/avatar.gd")
const Gunner = preload("res://enemies/gunner.gd")
const Arsenal = preload("res://weapons/arsenal.gd")

const MAX_PLAYERS := 9
const HUMAN_RESPAWN := 2.0
const BREAK := 15.0 # секунд между матчами
const SNAP_EVERY := 2 # тиков: 60 снимков в секунду
const REWIND := 0.5 # сек: дальше в прошлое выстрел не отматываем
const HELLO_TIME := 5.0
const MAX_BAD := 10
const FIRE_SLACK := 0.25 # сек: пакеты с выстрелами приходят пачками

var link := Link.new()
var clock := 0.0
var players := 4
var weapons := 0xFF
var pause_left := 0.0

var _next_id := 1
var _tick := 0
var _roster_due := false # рассылаем после разбора почты: кто-то мог как раз уходить
var _guests := {} # связь, ещё не назвавшая себя -> когда выгнать
var _humans := {} # связь -> Seat
var _kits: Array[Node] = []


class Seat extends RefCounted: # всё, что сервер помнит о подключённом человеке
	var who: Array
	var f: Fighter
	var last_t := 0.0 # когда пришло последнее место
	var fire_ok := 0.0
	var last_shot := 0.0
	var mags := []
	var bad := 0 # битых сообщений подряд игра не шлёт: это не наша игра


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_director.manual = true
	_director.ffa = true
	left = Rules.minutes * 60.0
	link.joined.connect(func(who: Array) -> void: _guests[who] = clock + HELLO_TIME)
	link.left.connect(_on_left)
	link.message.connect(_on_message)
	scored.connect(_on_scored)
	finished.connect(_on_finished)
	_kits = get_tree().get_nodes_in_group("medkits")
	for i in _kits.size():
		_kits[i].toggled.connect(func(on: bool) -> void: _tell_all(Link.KIT, [i, on]))
	for i in players:
		_add_bot(0.3 + 0.2 * i)


func open(port: int) -> Error:
	return link.host(port)


func _exit_tree() -> void:
	link.close()


func _physics_process(delta: float) -> void:
	clock += delta
	link.poll()
	if _roster_due:
		_roster_due = false
		_tell_roster()
	for who: Array in _guests.keys():
		if clock > _guests[who]:
			_guests.erase(who)
			link.kick(who)
	if over:
		pause_left -= delta
		if pause_left <= 0.0:
			_restart()
	else:
		super._physics_process(delta)
	for f in fighters:
		_remember(f)
	_tick += 1
	if _tick % SNAP_EVERY == 0:
		_send_snap()


# --- Состав ---

func _add(human: bool, title: String, color: Color) -> Fighter:
	var f := Fighter.new()
	f.id = _next_id
	_next_id = _next_id % 250 + 1
	while fighters.any(func(o: Fighter) -> bool: return o.id == _next_id):
		_next_id = _next_id % 250 + 1
	f.name = title
	f.color = color
	f.human = human
	fighters.append(f)
	return f


## Свободная пара имя и цвет.
func _free_look() -> Array:
	for row: Array in NAMES + [["ТОПАЗ", Color(0.0, 0.7, 1.0), Gunner.Body.Kind.GUNNER]]:
		if not fighters.any(func(f: Fighter) -> bool: return f.color == row[1]):
			return row
	return ["БОТ", Color.WHITE, Gunner.Body.Kind.GUNNER]


func _add_bot(wait: float) -> void:
	var look := _free_look()
	var f := _add(false, look[0], look[1])
	f.kind = look[2]
	f.wait = wait


## Бот с самым низким счётом. При равенстве тот, кто чаще умирал.
func worst_bot() -> Fighter:
	var worst: Fighter = null
	for f in fighters:
		if not f.human and (worst == null or f.kills < worst.kills or (f.kills == worst.kills and f.deaths > worst.deaths)):
			worst = f
	return worst


func _remove(f: Fighter) -> void:
	fighters.erase(f)
	if is_instance_valid(f.node):
		f.node.queue_free()


func humans() -> int:
	return _humans.size()


func _on_left(who: Array) -> void:
	_guests.erase(who)
	if not _humans.has(who):
		return
	var f: Fighter = _humans[who].f
	_humans.erase(who)
	_remove(f)
	_add_bot(1.0)
	log_line.emit("%s вышел, вместо него бот %s" % [f.name, fighters[-1].name])
	_roster_due = true


func _welcome(who: Array, version: int, nick: String, kind: int) -> void:
	_guests.erase(who)
	var no := ""
	if version != Link.VERSION:
		no = "ВЕРСИИ ИГРЫ И СЕРВЕРА РАЗНЫЕ"
	var bot := worst_bot()
	if no == "" and bot == null:
		no = "СЕРВЕР ПОЛОН"
	if no != "":
		link.send(who, Link.REFUSE, [no])
		_guests[who] = clock + 1.0 # дать ответу дойти и закрыть
		return
	_remove(bot)
	var f := _add(true, _clean_name(nick), bot.color)
	f.kind = Gunner.Body.known(kind)
	f.wait = 0.05
	var seat := Seat.new()
	seat.who = who
	seat.f = f
	_humans[who] = seat
	var tuning := {}
	for key: String in Tuning.PARAMS:
		if not key in Tuning.PERSONAL:
			tuning[key] = Tuning.values[key]
	link.send(who, Link.WELCOME, [f.id, Rules.frags, weapons, tuning, _kits.map(func(k: Node) -> bool: return k.ready_now), over, pause_left])
	log_line.emit("%s вошёл, бот %s уступил место" % [f.name, bot.name])
	_roster_due = true


func _clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges().substr(0, 14):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	out = out.strip_edges()
	if out == "":
		out = "ИГРОК"
	var free := out
	var n := 2
	while fighters.any(func(f: Fighter) -> bool: return f.name == free):
		free = "%s %d" % [out, n]
		n += 1
	return free


# --- Появление и смерть ---

func _bring(f: Fighter) -> void:
	f.life = f.life % 250 + 1
	f.set_meta("past", [])
	if not f.human:
		super._bring(f)
		f.node.shot.connect(func(from: Vector3, dir: Vector3) -> void: _tell_all(Link.BOLT, [f.id, from, dir]))
	else:
		if is_instance_valid(f.node):
			f.node.queue_free()
		var a := Avatar.new()
		a.kind = f.kind
		a.position = pick_spot()
		_director.add_child(a)
		f.node = a
		var seat := _seat(f)
		seat.mags = Arsenal.LIST.map(func(w: Dictionary) -> int: return w.mag)
		seat.last_t = clock
		a.hurt.connect(func(amount: float, from: Vector3) -> void: link.send(seat.who, Link.HURT, [a.health, amount, from]))
		a.healed.connect(func() -> void: link.send(seat.who, Link.HEALED, [a.health]))
		a.died.connect(func() -> void:
			f.wait = HUMAN_RESPAWN
			_on_kill(a.killer, f))
		link.send(seat.who, Link.SPAWN, [f.life, a.position])
	f.node.struck.connect(func(part: String, dir: Vector3) -> void: _tell_all(Link.FLINCH, [f.id, part, dir], false))


func _seat(f: Fighter) -> Seat:
	for s: Seat in _humans.values():
		if s.f == f:
			return s
	return null


func _on_scored(killer: Fighter, victim: Fighter) -> void:
	var fatal: Array = victim.node.fatal if victim.node.fatal.size() == 3 else ["chest", victim.node.global_position, Vector3.UP]
	_tell_all(Link.KILL, [killer.id if killer else 0, killer.kills if killer else 0, victim.id, victim.deaths] + fatal)
	log_line.emit("%s убил %s" % [killer.name, victim.name] if killer else "%s погиб" % victim.name)
	roster_changed.emit()


func _on_finished() -> void:
	pause_left = BREAK
	get_parent().process_mode = Node.PROCESS_MODE_DISABLED # мир замирает, сам матч работает всегда
	_tell_all(Link.OVER, [pause_left])
	log_line.emit("Матч окончен, первый: %s" % table()[0].name)


func _restart() -> void:
	get_parent().process_mode = Node.PROCESS_MODE_INHERIT
	over = false
	left = Rules.minutes * 60.0
	for n in _director.get_children():
		n.queue_free()
	for i in fighters.size():
		fighters[i].kills = 0
		fighters[i].deaths = 0
		fighters[i].node = null
		fighters[i].wait = 0.05 + 0.1 * i
	for kit in _kits:
		if not kit.ready_now:
			kit._away = 0.01
	_tell_all(Link.NEW_MATCH, [])
	_roster_due = true
	log_line.emit("Новый матч")


# --- Сообщения ---

func _tell_all(op: int, body: Variant, reliable := true) -> void:
	for who: Array in _humans:
		link.send(who, op, body, reliable)


func _tell_roster() -> void:
	_tell_all(Link.ROSTER, fighters.map(func(f: Fighter) -> Array: return [f.id, f.name, f.color, f.human, f.kills, f.deaths]))
	roster_changed.emit()


func _on_message(who: Array, op: int, data: PackedByteArray) -> void:
	if op == Link.HELLO and _guests.has(who):
		var hi := Link.unpack(data, [TYPE_INT, TYPE_STRING, TYPE_INT])
		if hi.is_empty() and Link.unpack(data, [TYPE_INT, TYPE_STRING]):
			hi = [1, "", 0] # игра первой версии вида не присылала: пусть получит внятный отказ
		if hi.is_empty():
			link.kick(who)
		else:
			_welcome(who, hi[0], hi[1], hi[2])
		return
	var seat: Seat = _humans.get(who)
	if seat == null:
		return
	var good := false
	match op:
		Link.PING:
			good = data.size() == 8
			if good:
				link.send(who, Link.PING, data, false)
		Link.STATE:
			var s := Pack.read_state(data)
			good = not s.is_empty()
			if good and not over:
				_move(seat, s)
		Link.FIRE:
			var shot := Link.unpack(data, [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT])
			good = not shot.is_empty()
			if good and not over:
				_fire(seat, shot[0], shot[1], shot[2], shot[3], shot[4])
		Link.RELOADED:
			var r := Link.unpack(data, [TYPE_INT])
			good = not r.is_empty()
			if good and r[0] >= 0 and r[0] < Arsenal.LIST.size() and not seat.mags.is_empty() \
					and clock - seat.last_shot > Arsenal.LIST[r[0]].reload * 0.8 - FIRE_SLACK:
				seat.mags[r[0]] = Arsenal.LIST[r[0]].mag
	if not good:
		seat.bad += 1
		if seat.bad > MAX_BAD:
			log_line.emit("%s шлёт непонятное, отключён" % seat.f.name)
			link.kick(who)
			_on_left(who)


## Новое место игрока. Слишком далеко или сквозь толстую стену: возвращаем назад.
func _move(seat: Seat, s: Dictionary) -> void:
	var a: Node3D = seat.f.node
	if not is_instance_valid(a) or not a.alive or s.life != seat.f.life:
		return
	var dt := minf(clock - seat.last_t, 0.5)
	var cap: float = Tuning.values.speed_cap
	var ok: bool = a.spot.distance_to(s.pos) <= (cap + 30.0) * dt + 1.5 and s.vel.length() < cap + 80.0
	if ok and a.spot.distance_to(s.pos) > 0.3:
		ok = _wall_between(a.spot + Vector3.UP * 0.9, s.pos + Vector3.UP * 0.9) < 1.0
	if not ok:
		link.send(seat.who, Link.MOVE_BACK, [seat.f.life, a.spot])
		return
	seat.last_t = clock
	a.apply(s)


## Толщина преграды по прямой, м.
func _wall_between(a: Vector3, b: Vector3) -> float:
	var space := _director.get_world_3d().direct_space_state
	var there := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	if there.is_empty():
		return 0.0
	var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(b, a, 1))
	return there.position.distance_to(back.position) if back else there.position.distance_to(b) + 1.0


# --- Выстрелы ---

func _remember(f: Fighter) -> void:
	if not is_instance_valid(f.node) or not f.has_meta("past"):
		return
	var past: Array = f.get_meta("past")
	past.append([clock, _place(f.node)])
	while past[0][0] < clock - REWIND - 0.1:
		past.pop_front()


func _place(n: Node3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, n.yaw if n is Avatar else n._yaw), n.global_position)


## Где боец был на экране стрелявшего.
func _past(f: Fighter, t: float) -> Transform3D:
	var past: Array = f.get_meta("past")
	for i in range(past.size() - 1, 0, -1):
		if past[i - 1][0] <= t:
			var k := clampf((t - past[i - 1][0]) / maxf(past[i][0] - past[i - 1][0], 0.0001), 0.0, 1.0)
			return past[i - 1][1].interpolate_with(past[i][1], k)
	return past[0][1]


func _fire(seat: Seat, life: int, gun: int, from: Vector3, dir: Vector3, t: float) -> void:
	var a: Node3D = seat.f.node
	if not is_instance_valid(a) or not a.alive or life != seat.f.life:
		return
	if gun < 0 or gun >= Arsenal.LIST.size() or weapons >> gun & 1 == 0 or dir.length_squared() < 0.5:
		return
	var spec: Dictionary = Arsenal.LIST[gun]
	if clock < seat.fire_ok - FIRE_SLACK or seat.mags[gun] <= 0:
		return
	if from.distance_to(a.eye()) > 3.0 or _wall_between(a.eye(), from) > 0.0:
		return
	seat.fire_ok = maxf(seat.fire_ok, clock - FIRE_SLACK) + spec.interval * 0.95
	seat.last_shot = clock
	seat.mags[gun] -= 1
	dir = dir.normalized()
	t = clampf(t, clock - REWIND, clock)

	var space := _director.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 300.0, 1))
	var to: Vector3 = wall.position if wall else from + dir * 300.0
	var normal: Vector3 = wall.normal if wall else Vector3.ZERO
	var best := {}
	for f in fighters:
		if f == seat.f or not is_instance_valid(f.node) or not f.node.alive:
			continue
		# Вместо того чтобы возвращать тело в прошлое, переносим пулю туда, где тело сейчас.
		var shift := _place(f.node) * _past(f, t).affine_inverse()
		var a0 := shift * from
		var a1 := shift * to
		var mid: Vector3 = f.node.global_position + Vector3.UP * 0.9
		if Geometry3D.get_closest_point_to_segment(mid, a0, a1).distance_to(mid) > 1.8:
			continue
		var q := PhysicsRayQueryParameters3D.create(a0, a1, 4)
		q.exclude = _parts_of_others(f)
		var hit := space.intersect_ray(q)
		if hit:
			to = shift.affine_inverse() * hit.position # дальше ищем только ближе
			normal = shift.basis.inverse() * hit.normal
			best = {part = hit.collider, pos = hit.position, dir = shift.basis * dir}
	for who: Array in _humans:
		if who != seat.who:
			link.send(who, Link.SHOT, [seat.f.id, gun, to, normal, not best.is_empty()])
	if best:
		var kind: String = best.part.take_hit(spec.damage, best.pos, best.dir, a)
		if kind != "":
			link.send(seat.who, Link.HIT, [kind])
	get_tree().call_group("enemies", "hear", a)


func _parts_of_others(only: Fighter) -> Array[RID]:
	var out: Array[RID] = []
	for f in fighters:
		if f != only and is_instance_valid(f.node):
			for p: RigidBody3D in f.node.parts.values():
				out.append(p.get_rid())
	return out


# --- Снимки ---

func _send_snap() -> void:
	if _humans.is_empty():
		return
	var rows := []
	for f in fighters:
		var n: Node3D = f.node if is_instance_valid(f.node) else null
		if n == null or not n.alive:
			continue
		var flags := Pack.ALIVE
		var row := {id = f.id, life = f.life, kind = f.kind, pos = n.global_position, vel = Vector3.ZERO if over else n.velocity, charge = 0.0, aim = Vector3.ZERO, lean = 0.0}
		if f.human:
			flags |= Pack.HUMAN | Pack.AIM | (Pack.CROUCH if n.crouched else 0)
			row.yaw = n.yaw
			row.aim = n.aim_point()
			row.lean = n.lean
		else:
			row.yaw = n._yaw
			if n.state == Gunner.State.FIGHT:
				flags |= Pack.AIM
				row.aim = n._aim
			row.charge = n.charge()
		row.flags = flags
		rows.append(row)
	_tell_all(Link.SNAP, Pack.snap(clock, pause_left if over else left, rows), false)
