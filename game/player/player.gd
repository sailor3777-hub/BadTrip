extends CharacterBody3D
## Движение по правилам Quake: трение и разгон на земле, стрейф-разгон в воздухе.

signal hurt(amount: float, from: Vector3)
signal healed
signal respawned
signal killed(by: Node3D) ## в матче: кто убил

const Step = preload("res://core/step.gd")
const Steps = preload("res://core/steps.gd")
const Gun = preload("res://weapons/gun.gd")
const EYE_HEIGHT := 1.6
const CROUCH_EYE := 1.0
const CROUCH_HEIGHT := 1.15
const CROUCH_JUMP_GRACE := 0.12 # сек: присед чуть раньше прыжка тоже считается crouch jump
const LEAN_ROLL := 0.22 # наклон головы в радианах при полном выносе
const HEAD_RADIUS := 0.2
const RADIUS := 0.4
const HEIGHT := 1.75
const STEP_HEIGHT := 0.45
const STOP_SPEED := 3.0
const DEG_PER_COUNT := 0.022 # как в Quake: градусов на отсчёт мыши при sens = 1
const MAX_HEALTH := 100.0
const DEATH_TIME := 2.0

var yaw := 0.0
var pitch := 0.0
var mouse_look := true
var peak_speed := 0.0
var health := MAX_HEALTH
var dead := false
var camera: Camera3D
var weapon: Gun
var recoil := Vector2.ZERO # подброс прицела от стрельбы: вверх и вбок, сам возвращается

var online := false # смертью, здоровьем и возвращением распоряжается сервер
var spawn_picker := Callable() # в матче: откуда выходить после смерти

var _spawn: Transform3D
var _jump_queued := false
var crouched := false
var lean := 0.0 # вынос головы в метрах: минус влево, плюс вправо

var _shape: CylinderShape3D
var _col: CollisionShape3D
var _head_shape: SphereShape3D
var _eye_offset := 0.0 # сглаживание ступенек и приседания
var _eye_prev := EYE_HEIGHT
var _lean_prev := 0.0
var _ground_crouch_time := 0.0
var _dead_time := 0.0
var _roll := 0.0


func _ready() -> void:
	add_to_group("player")
	add_to_group("fighters") # перед ними открываются ворота
	collision_mask = 1 | 8 # мир и тела врагов
	_register_actions()
	_spawn = global_transform
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25

	_shape = CylinderShape3D.new()
	_shape.radius = RADIUS
	_col = CollisionShape3D.new()
	_col.shape = _shape
	add_child(_col)
	_set_hull(false)
	_head_shape = SphereShape3D.new()
	_head_shape.radius = HEAD_RADIUS

	camera = Camera3D.new()
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.near = 0.03
	add_child(camera)
	camera.make_current()
	weapon = Gun.new()
	weapon.player = self
	camera.add_child(weapon)
	var steps := Steps.new()
	steps.name = "Steps"
	steps.mine = true
	add_child(steps)


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func respawn() -> void:
	health = MAX_HEALTH
	dead = false
	weapon.refill()
	global_transform = _spawn
	velocity = Vector3.ZERO
	yaw = 0.0
	if spawn_picker.is_valid():
		global_position = spawn_picker.call()
		yaw = _open_side()
	pitch = 0.0
	peak_speed = 0.0
	_set_hull(false)
	_eye_offset = 0.0
	_eye_prev = EYE_HEIGHT
	lean = 0.0
	_lean_prev = 0.0
	reset_physics_interpolation()
	respawned.emit()


## Куда смотреть при появлении: где дальше всего видно, а не в стену.
func _open_side() -> float:
	var best := 0.0
	var best_dist := -1.0
	for i in 16:
		var dir := Basis(Vector3.UP, TAU * i / 16.0) * Vector3.FORWARD
		var from := global_position + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 60.0, 1)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var dist: float = from.distance_to(hit.position) if hit else 60.0
		if dist > best_dist:
			best_dist = dist
			best = TAU * i / 16.0
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_look:
		var k := deg_to_rad(DEG_PER_COUNT * float(Tuning.values.sensitivity)) / weapon.zoom # в прицеле мышь медленнее во столько же раз
		yaw = wrapf(yaw - event.screen_relative.x * k, -PI, PI)
		pitch = clampf(pitch - event.screen_relative.y * k, -1.55, 1.55)
	elif event.is_action_pressed("respawn") and not spawn_picker.is_valid():
		respawn()


func _process(delta: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	var pos := get_global_transform_interpolated().origin
	var right := Basis(Vector3.UP, yaw).x
	var lean_now := lerpf(_lean_prev, lean, f)
	pos.y += lerpf(_eye_prev, eye_height(), f) - absf(lean_now) * 0.15
	pos += right * lean_now
	var side := velocity.dot(right)
	_roll = lerpf(_roll, clampf(-side * 0.0025, -0.035, 0.035), 1.0 - exp(-12.0 * delta))
	var tumble := 0.0
	if dead:
		var fall := smoothstep(0.0, 0.5, _dead_time)
		pos.y -= (eye_height() - 0.3) * fall
		tumble = 1.1 * fall
	camera.global_transform = Transform3D(Basis.from_euler(Vector3(clampf(pitch + recoil.x, -1.55, 1.55), yaw + recoil.y, _roll - lean_now * LEAN_ROLL / 0.6 + tumble)), pos)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(float(Tuning.values.fov)) * 0.5) / weapon.zoom))
	recoil *= exp(-9.0 * delta)


func _physics_process(delta: float) -> void:
	_eye_prev = eye_height()
	_eye_offset *= exp(-16.0 * delta)

	if dead:
		_dead_time += delta
		if _dead_time >= DEATH_TIME and not online:
			respawn()
	var input := Vector2.ZERO if dead else Input.get_vector("left", "right", "forward", "back")
	var wish := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
	wish = wish.normalized()

	if dead or not Input.is_action_pressed("jump"):
		_jump_queued = false
	elif Input.is_action_just_pressed("jump") or Tuning.auto_hop:
		_jump_queued = true

	var t: Dictionary = Tuning.values
	_update_crouch()
	_ground_crouch_time = _ground_crouch_time + delta if crouched and is_on_floor() else 0.0
	if is_on_floor() and not _jump_queued:
		_apply_friction(t.friction, delta)
		if is_zero_approx(input.x):
			_brake_strafe(float(t.strafe_stop) - float(t.friction), delta)
		var run := float(t.speed) * (float(t.crouch_speed) / 100.0 if crouched else 1.0)
		if Input.get_axis("lean_left", "lean_right") != 0.0:
			run *= float(t.lean_speed) / 100.0
		# Вбок чуть медленнее, чем вперёд. В воздухе не действует: распрыжка прежняя.
		var local := Basis(Vector3.UP, -yaw) * wish
		local.x *= float(t.strafe_speed) / 100.0
		run *= local.length()
		wish = (Basis(Vector3.UP, yaw) * local).normalized()
		_accelerate(wish, run, run, t.ground_accel, delta)
		velocity.y -= float(t.gravity) * delta
		_eye_offset -= Step.climb(self, velocity * delta, STEP_HEIGHT)
	else:
		if is_on_floor():
			# Прыжок в тот же тик, что и приземление: трение не успевает съесть скорость.
			_jump_queued = false
			velocity.y = sqrt(2.0 * float(t.gravity) * float(t.jump_height))
			var tuck := Vector3.UP * (HEIGHT - CROUCH_HEIGHT)
			if crouched and _ground_crouch_time < CROUCH_JUMP_GRACE and not test_move(global_transform, tuck):
				global_position += tuck
				_eye_offset -= tuck.y
		_accelerate(wish, minf(t.air_control, t.speed), t.speed, t.air_accel, delta)
		velocity.y -= float(t.gravity) * delta

	var flat := Vector2(velocity.x, velocity.z).limit_length(t.speed_cap)
	velocity.x = flat.x
	velocity.z = flat.y

	move_and_slide()
	_update_head(delta)
	peak_speed = maxf(peak_speed, horizontal_speed())
	if global_position.y < -30.0 and not online:
		respawn()


func _apply_friction(friction: float, delta: float) -> void:
	var speed := horizontal_speed()
	if speed < 0.01:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var drop := maxf(speed, STOP_SPEED) * friction * delta
	var k := maxf(speed - drop, 0.0) / speed
	velocity.x *= k
	velocity.z *= k


## Добавочное торможение боковой скорости, когда A/D отпущены.
func _brake_strafe(extra: float, delta: float) -> void:
	if extra <= 0.0:
		return
	var right := Basis(Vector3.UP, yaw).x
	var side := velocity.dot(right)
	var drop := maxf(absf(side), STOP_SPEED) * extra * delta
	velocity -= right * signf(side) * minf(drop, absf(side))


## Ограничивается не вся скорость, а её проекция на направление ввода.
## Отсюда и берётся знаменитый разгон стрейфом.
func _accelerate(dir: Vector3, limit: float, speed: float, accel: float, delta: float) -> void:
	var add := limit - velocity.dot(dir)
	if add > 0.0:
		velocity += dir * minf(accel * speed * delta, add)


## Точка головы с учётом приседа и наклона: сюда смотрят и попадают враги.
func head_point() -> Vector3:
	return global_position + Vector3.UP * eye_height() + Basis(Vector3.UP, yaw).x * lean


func take_damage(amount: float, from: Vector3, by: Node3D = null) -> void:
	if dead:
		return
	health = maxf(health - amount, 0.0)
	hurt.emit(amount, from)
	if health <= 0.0:
		dead = true
		_dead_time = 0.0
		killed.emit(by)


## Удар, посчитанный сервером.
func hurt_by_server(left: float, amount: float, from: Vector3) -> void:
	if dead:
		return
	health = left
	hurt.emit(amount, from)
	if health <= 0.0:
		dead = true
		_dead_time = 0.0


func heal(amount: float) -> bool:
	if dead or health >= MAX_HEALTH:
		return false
	health = minf(health + amount, MAX_HEALTH)
	healed.emit()
	return true


func eye_height() -> float:
	return (CROUCH_EYE if crouched else EYE_HEIGHT) + _eye_offset


## На земле опускается голова, в воздухе поджимаются ноги: это и есть crouch jump.
func _update_crouch() -> void:
	var want := Input.is_action_pressed("crouch")
	var tuck := HEIGHT - CROUCH_HEIGHT
	if want and not crouched:
		if not is_on_floor():
			_set_hull(true)
			global_position.y += tuck
		elif not _jump_queued: # прыжок и присед разом: сначала отрываемся, потом поджимаем
			_set_hull(true)
			_eye_offset += EYE_HEIGHT - CROUCH_EYE
	elif crouched and not want:
		var drop := 0.0
		if not is_on_floor():
			var hit := KinematicCollision3D.new()
			drop = tuck
			if test_move(global_transform, Vector3.DOWN * tuck, hit):
				drop = hit.get_travel().length()
		var grow := tuck - drop
		if grow > 0.001 and test_move(global_transform, Vector3.UP * grow):
			return # над головой низко, остаёмся в приседе
		global_position.y -= drop
		_set_hull(false)
		_eye_offset -= grow


func _set_hull(low: bool) -> void:
	crouched = low
	_shape.height = CROUCH_HEIGHT if low else HEIGHT
	_col.position.y = _shape.height * 0.5


## Наклон не проходит сквозь стены, а голова при приседании не вылезает в потолок.
func _update_head(delta: float) -> void:
	_lean_prev = lean
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _head_shape
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var base := global_position + Vector3.UP * (CROUCH_EYE if crouched else EYE_HEIGHT)
	if _eye_offset > 0.0:
		q.transform = Transform3D(Basis(), base - Vector3.UP * 0.1)
		q.motion = Vector3.UP * (_eye_offset + 0.1)
		_eye_offset = minf(_eye_offset, maxf(q.motion.y * space.cast_motion(q)[0] - 0.1, 0.0))
	var goal := Input.get_axis("lean_left", "lean_right") * float(Tuning.values.lean)
	var next := lerpf(lean, goal, 1.0 - exp(-14.0 * delta))
	if absf(next) < 0.001:
		next = 0.0
	if next != 0.0:
		q.transform = Transform3D(Basis(), base - Vector3.UP * 0.1)
		q.motion = Basis(Vector3.UP, yaw).x * next
		next *= space.cast_motion(q)[0]
	lean = next


func _register_actions() -> void:
	# Физические клавиши: работают и в русской раскладке.
	var keys := {
		"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN],
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "crouch": [KEY_CTRL, KEY_C],
		"lean_left": [KEY_Q], "lean_right": [KEY_E], "respawn": [KEY_T], "reload": [KEY_R],
		"menu": [KEY_ESCAPE, KEY_TAB], "fullscreen": [KEY_F11],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for key: Key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", click)
	if not InputMap.has_action("aim"):
		InputMap.add_action("aim")
		var right_click := InputEventMouseButton.new()
		right_click.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("aim", right_click)
