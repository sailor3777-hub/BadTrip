extends CharacterBody3D
## Стрелок. Стоит или бродит, пока не увидит или не услышит игрока. Потом преследует,
## кружит и стреляет очередями. Перед очередью глаз и пушка разгораются: время уходить.
## В deathmatch (ffa) рыскает по карте и дерётся с любым, кого увидит.

signal died
signal shot(from: Vector3, dir: Vector3) ## вылетел заряд
signal struck(part: String, dir: Vector3) ## в него попали

enum State { IDLE, HUNT, FIGHT }

const Body = preload("res://enemies/gunner_body.gd")
const Sound = preload("res://core/sound.gd")
const Steps = preload("res://core/steps.gd")
const Room = preload("res://world/test_room.gd")
const Synth = preload("res://core/synth.gd")
const Step = preload("res://core/step.gd")
const Bolt = preload("res://enemies/bolt.gd")

const BODY_LAYER := 8 # тело толкается с игроком, но пули его не видят

# По Body.Kind. roam: в deathmatch не гуляет, а рыщет. Оптимус крепче и точнее, зато медленнее и стреляет реже.
# Спецназовец быстрый и бьёт длинной очередью. Чёрный киборг самый быстрый, но хрупкий, белый крепче и спокойнее.
# Ковбойша стреляет реже (pause растягивает паузы между очередями), зато точнее всех.
const SPECS := [
	{health = 120.0, run = 5.5, fight = 3.8, walk = 1.8, roam = 4.6, burst = 3, spread = 1.2, voice = 1.0},
	{health = 160.0, run = 4.7, fight = 3.0, walk = 1.5, roam = 4.0, burst = 2, spread = 0.7, voice = 0.8},
	{health = 130.0, run = 5.8, fight = 4.2, walk = 1.8, roam = 4.9, burst = 4, spread = 1.1, voice = 0.62},
	{health = 100.0, run = 6.0, fight = 4.4, walk = 1.9, roam = 5.1, burst = 3, spread = 0.8, voice = 1.5},
	{health = 145.0, run = 5.1, fight = 3.3, walk = 1.6, roam = 4.3, burst = 3, spread = 0.9, voice = 1.35},
	{health = 115.0, run = 5.4, fight = 3.6, walk = 1.8, roam = 4.5, burst = 2, spread = 0.5, voice = 1.65, pause = 1.35},
]
const GRAVITY := 25.0
const EYE := 1.7
const SIGHT := 45.0
const SIGHT_CONE := 65.0 # градусов в каждую сторону, пока спокоен
const HEARING := 32.0
const FFA_HEARING := 22.0
const REACTION := 0.35
const WINDUP := 0.45
const BURST_GAP := 0.14
const CORPSE_TIME := 9.0 # последние полторы секунды тело тает

var player: CharacterBody3D # на сервере его нет: там люди стоят в одном ряду с ботами
var target: Node3D # с кем дерётся: игрок, а в deathmatch любой
var ffa := false
var killer: Node3D
var fatal := [] # [часть, точка, направление] смертельного попадания
var dead: bool:
	get: return not alive
var state := State.IDLE
var health: float = SPECS[0].health
var kind := Body.Kind.GUNNER: # задать до появления на карте
	set(v):
		kind = v
		_spec = SPECS[v]
		_body.kind = v
		health = _spec.health
var alive := true
var sees := false
var parts := {}

var _agent: NavigationAgent3D
var _body := Body.new()
var _spec: Dictionary = SPECS[0]
var _yaw := 0.0
var _aim := Vector3.ZERO
var _last_seen := Vector3.ZERO
var _seen_for := 0.0
var _lost_for := 99.0
var _sense_t := 0.0
var _strafe := 1.0
var _strafe_t := 0.0
var _next_burst := 0.8
var _wind := 0.0
var _burst := 0
var _burst_t := 0.0
var _wait := 1.0
var _goal := Vector3.ZERO
var _stagger := 0.0
var _dead_t := 0.0
var _voice := {}

static var _streams := {}


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("fighters")
	collision_layer = BODY_LAYER
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.3
	var shape := CylinderShape3D.new()
	shape.radius = 0.36
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 1.0 # с запасом: на лестнице точки пути висят над ступеньками
	_agent.target_desired_distance = 0.9
	add_child(_agent)
	add_child(_body)
	_body.setup(self, _yaw)
	parts = _body.parts
	_voice = make_voice(self)
	add_steps(self, _body)
	_goal = global_position
	target = player
	if player:
		player.weapon.fired.connect(func() -> void: hear(player))


func _physics_process(delta: float) -> void:
	if not alive:
		_dead_t += delta
		_body.fade(clampf((_dead_t - CORPSE_TIME) / 1.5 + 1.0, 0.0, 1.0))
		if _dead_t > CORPSE_TIME:
			queue_free()
		return
	if not is_instance_valid(target): # вышел из игры
		target = player
		state = State.IDLE
		_calm()
	_sense_t -= delta
	if _sense_t <= 0.0:
		_sense_t += 0.1
		_sense(0.1)
	var wish := Vector3.ZERO
	match state:
		State.IDLE:
			wish = _idle(delta)
		State.HUNT:
			wish = _hunt()
		State.FIGHT:
			wish = _fight(delta)
	_stagger = maxf(_stagger - delta, 0.0)
	if _stagger > 0.0:
		wish *= 0.2
	for other: Node3D in get_tree().get_nodes_in_group("enemies"):
		var away: Vector3 = global_position - other.global_position
		if other != self and other.alive and away.length() < 1.1:
			wish += Vector3(away.x, 0, away.z).normalized() * 1.5
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish, 32.0 * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	if is_on_floor():
		Step.climb(self, velocity * delta, 0.45)
	move_and_slide()
	_pose(delta)


# --- Чувства ---

func _sense(step: float) -> void:
	if ffa and _wind <= 0.0 and _burst == 0:
		_choose_target()
	sees = _can_see()
	if target == null:
		return
	if sees:
		_seen_for += step
		_lost_for = 0.0
		_last_seen = target.global_position
	else:
		_seen_for = 0.0
		_lost_for += step
	if target.dead:
		state = State.IDLE
		target = player
		_calm()
	elif state == State.IDLE and _seen_for >= REACTION:
		alert()
	elif state == State.FIGHT and _lost_for > 0.6 and _burst == 0:
		state = State.HUNT
		_calm()
	elif state == State.HUNT and sees:
		state = State.FIGHT
	elif state == State.HUNT and _lost_for > (5.0 if ffa else 12.0):
		state = State.IDLE


## Ближайший видимый. Прежний противник чуть желаннее, чтобы не метаться между двумя.
func _choose_target() -> void:
	var best: Node3D = null
	var best_dist := INF
	for who: Node3D in get_tree().get_nodes_in_group("enemies") + [player]:
		if who == null or who == self or who.dead:
			continue
		var dist := global_position.distance_to(who.global_position) * (0.65 if who == target else 1.0)
		if dist < best_dist and _can_see(who):
			best = who
			best_dist = dist
	if best and best != target:
		target = best
		_seen_for = 0.0


func head_point() -> Vector3:
	return parts.head.global_position


func _can_see(who: Node3D = null) -> bool:
	if who == null:
		who = target
	if who == null or who.dead:
		return false
	var eye := global_position + Vector3.UP * EYE
	# Сначала грудь, потом голова: из-за угла может торчать только она.
	for point: Vector3 in [who.global_position + Vector3.UP * 0.9, who.head_point()]:
		var to := point - eye
		if to.length() > SIGHT:
			continue
		if (state == State.IDLE or who != target) and to.length() > 4.0:
			var facing := Vector3(-sin(_yaw), 0, -cos(_yaw))
			if rad_to_deg(facing.angle_to(Vector3(to.x, 0, to.z))) > SIGHT_CONE:
				continue
		var q := PhysicsRayQueryParameters3D.create(eye, point, 1)
		if player:
			q.exclude = [player.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			if who == target:
				_aim = point
			return true
	return false


func alert() -> void:
	if state == State.IDLE:
		_say("alert")
		_next_burst = randf_range(0.35, 0.8)
	state = State.FIGHT if sees else State.HUNT
	_last_seen = target.global_position
	_lost_for = 0.0


## Чей-то выстрел. В тренировке это тревога, в матче просто идёт посмотреть, кто там шумит.
func hear(who: Node3D) -> void:
	if not alive or state != State.IDLE or who == self or who.dead:
		return
	var dist := global_position.distance_to(who.global_position)
	if ffa:
		if dist < FFA_HEARING:
			_goal = who.global_position
			_wait = 8.0
	elif dist < HEARING:
		alert()


# --- Поведение: каждое возвращает желаемую скорость ---

func _roam(delta: float) -> Vector3:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 15.0
		_goal = NavigationServer3D.map_get_random_point(get_world_3d().navigation_map, 1, true)
	var v := _walk_to(_goal, _spec.roam)
	if v == Vector3.ZERO:
		_wait = minf(_wait, 0.4) # дошёл, осмотрелся, дальше
		_yaw += 2.2 * delta
	_turn_to(v, 7.0 * delta)
	return v


func _idle(delta: float) -> Vector3:
	if ffa:
		return _roam(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(3.0, 6.0)
		for i in 12: # случайная точка бывает на другом конце карты, ищем поближе
			var point := NavigationServer3D.map_get_random_point(get_world_3d().navigation_map, 1, true)
			if point.distance_to(global_position) < 14.0:
				_goal = point
				break
	var v := _walk_to(_goal, _spec.walk)
	if v != Vector3.ZERO:
		_turn_to(v, 4.0 * delta)
	return v


func _hunt() -> Vector3:
	# Первые секунды догадывается, куда ты свернул, потом идёт к последнему месту.
	var v := _walk_to(target.global_position if _lost_for < 4.0 else _last_seen, _spec.run)
	if v != Vector3.ZERO:
		_turn_to(v, 9.0 * get_physics_process_delta_time())
	else:
		_yaw += 2.2 * get_physics_process_delta_time()
	return v


func _fight(delta: float) -> Vector3:
	var to := _aim - global_position
	to.y = 0.0
	var dist := to.length()
	_turn_to(to, 10.0 * delta)

	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(0.7, 1.6)
		_strafe = -_strafe if randf() < 0.7 else _strafe
	var toward := to / maxf(dist, 0.01)
	var side := toward.cross(Vector3.UP) * _strafe
	var wish: Vector3 = side * _spec.fight
	if dist < 6.0:
		wish = (side - toward).normalized() * _spec.fight

	# С открытым меню не стреляем: человек крутит ползунки.
	if player == null or player.mouse_look:
		_update_gun(delta)
	if _wind > 0.0 or _burst > 0:
		wish *= 0.35
	if dist > 15.0:
		# Далеко: сближается по дороге, а не кружит.
		var path := _walk_to(target.global_position, _spec.run * 0.8)
		if path != Vector3.ZERO:
			return path * (0.35 if _wind > 0.0 or _burst > 0 else 1.0)
	return _keep_on_ground(wish)


func _update_gun(delta: float) -> void:
	if _burst > 0:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_burst_t += BURST_GAP
			_burst -= 1
			_shoot()
			if _burst == 0:
				_next_burst = randf_range(1.1, 1.9) * _spec.get("pause", 1.0)
	elif _wind > 0.0:
		_wind -= delta
		if _wind <= 0.0:
			_burst = _spec.burst
			_burst_t = 0.0
	elif sees:
		_next_burst -= delta
		if _next_burst <= 0.0:
			_wind = WINDUP
			_say("charge")


func _calm() -> void:
	_wind = 0.0
	_burst = 0
	_next_burst = maxf(_next_burst, 0.4)


func _shoot() -> void:
	var eye := global_position + Vector3.UP * (EYE - 0.25)
	var from := _body.muzzle()
	# Если пушка упёрлась в стену, стреляем от груди, а не сквозь неё.
	var q := PhysicsRayQueryParameters3D.create(eye, from, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		from = eye
	var flight := from.distance_to(_aim) / Bolt.SPEED
	var lead: Vector3 = target.velocity * flight * 0.5
	lead.y = 0.0
	var dir := (_aim + lead - from).normalized()
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * tan(deg_to_rad(_spec.spread))
	var b := Basis.looking_at(dir, Vector3.UP)
	dir = (b * Vector3(off.x, off.y, -1)).normalized()
	var bolt := Bolt.new()
	bolt.player = player
	bolt.shooter = self
	bolt.ffa = ffa
	get_parent().add_child(bolt)
	bolt.launch(from, dir)
	_body.kick()
	shot.emit(from, dir)
	if ffa:
		get_tree().call_group("enemies", "hear", self)
	_say("shoot", randf_range(0.93, 1.07))


func _walk_to(point: Vector3, speed: float) -> Vector3:
	if _agent.target_position.distance_to(point) > 0.5:
		_agent.target_position = point
	if _agent.is_navigation_finished():
		return Vector3.ZERO
	var to := _agent.get_next_path_position() - global_position
	to.y = 0.0
	return to.normalized() * speed


## Кружит, но не шагает в яму и не трётся о стены.
func _keep_on_ground(wish: Vector3) -> Vector3:
	if wish.length_squared() < 0.01:
		return wish
	var ahead := global_position + wish.normalized() * 0.8
	var near := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, ahead)
	if Vector2(near.x - ahead.x, near.z - ahead.z).length() < 0.35 and absf(near.y - ahead.y) < 1.0:
		return wish
	_strafe = -_strafe
	_strafe_t = randf_range(0.7, 1.6)
	return Vector3.ZERO


func _turn_to(dir: Vector3, amount: float) -> void:
	if Vector2(dir.x, dir.z).length_squared() > 0.0001:
		_yaw = rotate_toward(_yaw, atan2(-dir.x, -dir.z), amount)


# --- Урон ---

func hit_part(part: RigidBody3D, damage: float, pos: Vector3, dir: Vector3, by: Node3D = null) -> String:
	if not alive:
		part.apply_impulse(dir * part.mass * 3.5, pos - part.global_position)
		return ""
	health -= damage * part.damage_scale
	_body.flinch(part.name, dir)
	_stagger = 0.12
	struck.emit(String(part.name), dir)
	if by == null:
		by = player
	if health <= 0.0:
		killer = by
		fatal = [String(part.name), pos, dir]
		_die(part, pos, dir)
		return "kill"
	if ffa and by and by != target and not by.dead and (state != State.FIGHT or randf() < 0.5):
		target = by # обернуться на того, кто стреляет
		sees = _can_see()
	if is_instance_valid(target) and not target.dead:
		alert()
	if part.name == "head":
		_calm() # выстрел в голову сбивает прицел
		return "head"
	return "hit"


func _die(struck: RigidBody3D, pos: Vector3, dir: Vector3) -> void:
	alive = false
	collision_layer = 0
	collision_mask = 0
	_body.fall(struck, pos, dir, velocity)
	velocity = Vector3.ZERO
	_say("death")
	died.emit()


# --- Тело ---

func paint(color: Color) -> void:
	_body.color = color


func _pose(delta: float) -> void:
	_body.pose(delta, velocity, _yaw, _aim if state == State.FIGHT else Vector3.INF, charge())


## Насколько разгорелась пушка перед очередью, 0..1.
func charge() -> float:
	return 1.0 - _wind / WINDUP if _wind > 0.0 else (1.0 if _burst > 0 else 0.0)


## Серверу слушать некому, ему шаги не нужны.
static func add_steps(owner_body: Node3D, body: Node3D) -> void:
	if Room.bare:
		return
	var steps := Steps.new()
	steps.name = "Steps"
	steps.body = body
	owner_body.add_child(steps)


static func make_voice(owner_body: Node3D) -> Dictionary:
	var voice := {}
	if _streams.is_empty():
		_streams = {
			"alert": Synth.sweep(140.0, 420.0, 0.32, 0.35, 4.0, 0.8),
			"charge": Synth.hum(WINDUP),
			"shoot": Synth.thud(),
			"death": Synth.sweep(520.0, 38.0, 0.75, 0.5, 3.5, 1.0),
		}
	for key: String in _streams:
		var a := AudioStreamPlayer3D.new()
		a.stream = _streams[key]
		a.unit_size = 9.0
		a.max_polyphony = 3
		a.position.y = 1.4
		owner_body.add_child(a)
		voice[key] = a
	return voice


func _say(key: String, pitch := 1.0) -> void:
	Sound.play(_voice[key], pitch * _spec.voice)
