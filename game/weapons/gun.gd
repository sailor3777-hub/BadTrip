extends Node3D
## Оружие в руках игрока: стрельба, перезарядка, смена ствола. Пуля летит туда, где прицел.
## Сами стволы и их числа в arsenal.gd.

signal target_hit(kind: String) ## "hit", "head" или "kill"

signal fired

signal shot(from: Vector3, dir: Vector3) ## куда ушла пуля: для сервера

signal reloaded(index: int)

signal switched(index: int)

signal scoped(on: bool)

const Model = preload("res://weapons/gun_model.gd")
const Arsenal = preload("res://weapons/arsenal.gd")
const Hands = preload("res://weapons/hands.gd")
const Grip = preload("res://weapons/grip.gd")
const Fx = preload("res://weapons/bullet_fx.gd")
const Sound = preload("res://core/sound.gd")
const Synth = preload("res://core/synth.gd")

const CLICK_BUFFER := 0.12 # щелчок чуть раньше срока не теряется
const RANGE := 300.0
const RELOAD_TIME := 1.45 # движения рук расписаны на это время, у других стволов растягиваются
const SWITCH_TIME := 0.36
const AIM_TIME := 0.14
const EYE := 0.20 # от глаза до стекла коллиматора
const BOLT_START := 0.28 # сек после выстрела, когда рука берётся за затвор
const BOLT_TIME := 0.85

var player: CharacterBody3D
var index := 0
var spec: Dictionary = Arsenal.LIST[0]
var mag_size: int = spec.mag
var ammo := mag_size
var trigger_held := false
var allowed := 0xFF # какие стволы разрешены: бит на ствол
var zoom := 1.0 # во сколько раз приближает прицел сейчас
var in_scope := false
var reloading := false
var fx: Fx

var _models: Array[Model] = []
var _ammo_left := [] # патроны в отложенных стволах
var _want := 0
var _swap := 1.0 # доля смены: до половины убираем старый, потом достаём новый
var _dry := false # перезаряжаем пустой: нужно взвести
var _level := 0 # какое приближение выбрано правой кнопкой, 0: без прицела
var _aim := 0.0 # поднесён ли прицел к глазу
var _reload_queued := false
var _shell_due := false
var _bolt_rang := false
var _model: Model
var _hands: Hands
var _cooldown := 0.0
var _click := 0.0
var _since_shot := 9.0
var _reload_t := 0.0
var _reload_step := 0
var _slide_locked := false
var _bloom := 0.0 # градусы, растут от частой стрельбы
var _kick := 0.0
var _kick_roll := 0.0
var _bob := 0.0
var _bob_amount := 0.0
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _fall := 0.0
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _hand_flash: OmniLight3D # отдельный слабый отсвет на руках
var _sounds := {}


func _ready() -> void:
	for row: Dictionary in Arsenal.LIST:
		var m: Model = row.model.new()
		m.visible = false
		add_child(m)
		_models.append(m)
		_ammo_left.append(row.mag)
	_model = _models[0]
	_hands = Hands.new()
	add_child(_hands)
	_hands.place("r", Grip.hand("r"), Grip.ELBOW.r)
	_hands.pose("r", Grip.CURLS.r)
	fx = Fx.new()
	player.get_parent().add_child.call_deferred(fx)
	_add_view_light(Vector3(-1.1, 1.2, 0.5), Color(1.0, 0.95, 0.88), 1.7)
	_add_view_light(Vector3(0.2, 1.4, -1.3), Color(0.72, 0.75, 1.0), 1.7)
	_add_view_light(Vector3(1.3, -0.1, -0.8), Color(0.3, 0.95, 1.0), 1.1)
	_make_flash()
	_make_sounds()
	_take(0)


func _unhandled_input(event: InputEvent) -> void:
	if not player.mouse_look or player.dead: # открыто меню или убит
		return
	if event.is_action_pressed("fire"):
		trigger_held = true
		pull_trigger()
	elif event.is_action_pressed("aim"):
		cycle_scope()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		var next := posmod(_want + step, _models.size())
		while allowed >> next & 1 == 0:
			next = posmod(next + step, _models.size())
		select(next)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + _models.size():
		select(event.physical_keycode - KEY_1)
	elif event.is_action_pressed("reload"):
		start_reload()


func pull_trigger() -> void:
	_click = CLICK_BUFFER


## Правая кнопка по кругу: ближе, ещё ближе, без прицела. У коллиматора одно приближение.
func cycle_scope() -> void:
	if spec.has("zoom") and not reloading and _swap >= 1.0:
		_level = (_level + 1) % (spec.zoom.size() + 1)


func _update_scope(delta: float) -> void:
	# После выстрела глаз отрывается от прицела, рука передёргивает затвор, и прицел возвращается сам.
	var on: bool = _level > 0 and not reloading and _swap >= 1.0 and player.mouse_look and not player.dead
	on = on and (_since_shot < 0.1 or _cooldown <= AIM_TIME)
	_aim = move_toward(_aim, 1.0 if on else 0.0, delta / AIM_TIME)
	var red: bool = spec.get("red_dot", false)
	if not on and not red:
		_aim = minf(_aim, 0.8) # отрываемся сразу
	var now := _aim >= 1.0
	if red: # ствол на виду, поэтому приближаем плавно
		zoom = lerpf(1.0, spec.zoom[0], smoothstep(0.0, 1.0, _aim))
	elif now:
		var goal: float = spec.zoom[_level - 1]
		zoom = goal if not in_scope else lerpf(zoom, goal, 1.0 - exp(-30.0 * delta))
	else:
		zoom = 1.0
	if now != in_scope:
		in_scope = now
		_model.visible = red or not now
		_hands.visible = red or not now
		scoped.emit(now)


## Сменить ствол. Недоделанная перезарядка пропадает, патроны в отложенном помнятся.
func select(i: int) -> void:
	if i == _want or allowed >> i & 1 == 0:
		return
	_want = i
	reloading = false
	_level = 0
	_reload_queued = false
	_click = 0.0
	if _swap >= 0.5: # новый уже на виду: убираем и его, с того же места
		_swap = 1.0 - _swap if _swap < 1.0 else 0.0
	switched.emit(i)


## Разрешить только эти стволы и взять первый из них, если нынешний нельзя.
func allow(mask: int) -> void:
	allowed = mask & 0xFF if mask & 0xFF else 0xFF
	if allowed >> index & 1 == 0:
		_want = 0
		while allowed >> _want & 1 == 0:
			_want += 1
		_take(_want)
		switched.emit(_want)


## Сервер подтвердил попадание.
func confirm(kind: String) -> void:
	_play(kind)
	target_hit.emit(kind)


func shot_sound(i: int) -> AudioStream:
	return _sounds["shot_" + Arsenal.LIST[i].id].stream


func _take(i: int) -> void:
	_level = 0
	_ammo_left[index] = ammo
	_model.visible = false
	index = i
	spec = Arsenal.LIST[i]
	mag_size = spec.mag
	ammo = _ammo_left[i]
	_model = _models[i]
	_model.visible = true
	_slide_locked = spec.holds_open and ammo == 0
	_dry = false
	_shell_due = false
	_since_shot = 9.0
	_cooldown = 0.0
	_bloom = 0.0
	_kick = 0.0
	_flash.position = _model.muzzle + Vector3(0, 0, -0.012)
	_hand_flash.position = _model.muzzle + Vector3(0, 0.08, -0.08)


func refill() -> void:
	for i in _models.size():
		_ammo_left[i] = Arsenal.LIST[i].mag
	ammo = mag_size
	_dry = false
	trigger_held = false
	_level = 0
	_reload_queued = false
	reloading = false
	_slide_locked = false
	_click = 0.0


func start_reload() -> void:
	if spec.get("bolt", false) and _cooldown > 0.0: # сначала дослать затвор
		_reload_queued = true
		return
	if not reloading and _swap >= 1.0 and ammo < mag_size:
		_level = 0
		_dry = ammo == 0
		reloading = true
		_reload_t = 0.0
		_reload_step = 0


func _process(delta: float) -> void:
	visible = not player.dead
	if player.dead:
		_level = 0
		_update_scope(delta)
		_flash_light.light_energy = 0.0
		_hand_flash.light_energy = 0.0
		return
	_cooldown -= delta
	_since_shot += delta
	_bloom = maxf(_bloom - 5.0 * delta, 0.0)
	if _swap < 1.0:
		_swap = minf(_swap + delta / SWITCH_TIME, 1.0)
		if _swap >= 0.5 and index != _want:
			_take(_want)
	if _reload_queued and _cooldown <= 0.0:
		_reload_queued = false
		start_reload()
	trigger_held = trigger_held and player.mouse_look and Input.is_action_pressed("fire")
	if trigger_held and spec.auto and ammo > 0:
		_click = maxf(_click, delta * 2.0) # очередь, пока кнопка нажата
	if _click > 0.0:
		if _cooldown <= 0.0 and not reloading and _swap >= 1.0:
			_click = 0.0
			if ammo > 0:
				_fire(delta)
			else:
				_play("dry")
				start_reload()
		_click -= delta
	if reloading:
		_advance_reload(delta)
	_update_scope(delta)
	_animate(delta)


func _fire(delta: float) -> void:
	ammo -= 1
	# У очереди остаток кадра не теряется, иначе темп зависел бы от FPS.
	_cooldown = spec.interval + (maxf(_cooldown, -delta) if spec.auto else 0.0)
	_since_shot = 0.0
	_slide_locked = spec.holds_open and ammo == 0

	var cam: Camera3D = player.camera
	var red: bool = spec.get("red_dot", false)
	var wide: float = spec.get("hip", spec.spread) + _bloom
	if in_scope: # через коллиматор очередь расходится вдвое меньше, в оптике разброса нет
		wide = spec.spread + (_bloom * 0.5 if red else 0.0)
	var spread := deg_to_rad(wide * float(Tuning.values.pistol_spread) / 100.0)
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * tan(spread)
	var dir := (cam.global_basis * Vector3(off.x, off.y, -1.0)).normalized()
	var from := cam.global_position
	var to := from + dir * RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	q.collision_mask = 0xFFFFFFFF & ~8 # тело врага для ходьбы, пули бьют в его части
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider.has_method("take_hit"):
			fx.body_hit(hit.position, hit.normal)
			var kind: String = hit.collider.take_hit(spec.damage, hit.position, dir)
			if kind != "":
				confirm(kind)
		else:
			fx.impact(hit.position, hit.normal)
	var muzzle := _to_world(_model.muzzle)
	fx.tracer(muzzle, to)
	if spec.get("bolt", false):
		_shell_due = true # гильзу выбросит рука, когда откроет затвор
		_bolt_rang = false
	else:
		_eject()

	var recoil := float(Tuning.values.pistol_recoil) / 100.0
	player.recoil += Vector2(deg_to_rad(spec.recoil.x), deg_to_rad(randf_range(-spec.recoil.y, spec.recoil.y))) * recoil
	_bloom = minf(_bloom + spec.bloom, spec.bloom_max)
	_kick = minf(_kick + spec.kick, 1.6 * maxf(spec.kick, 0.6))
	_kick_roll = randf_range(-1.0, 1.0)
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.2) * spec.flash * (0.5 if in_scope else 1.0) # не закрывать цель
	_flash_light.global_position = muzzle
	_play("shot_" + spec.id, randf_range(0.96, 1.04))
	fired.emit()
	shot.emit(from, dir)


func _eject() -> void:
	var side: Basis = player.camera.global_basis
	fx.eject(
		Transform3D(side * Basis(Vector3.RIGHT, PI / 2), _to_world(_model.eject)),
		player.velocity + side * Vector3(randf_range(1.8, 2.6), randf_range(1.6, 2.4), randf_range(0.0, 0.7)), player, spec.shell)


## Продольный затвор: [рука на рукоятке, рукоятка поднята, затвор оттянут], всё от 0 до 1.
func _bolt() -> Array:
	if not spec.get("bolt", false):
		return [0.0, 0.0, 0.0]
	var x := (_since_shot - BOLT_START) / BOLT_TIME
	if reloading:
		x = (_phase() - 0.9) / 0.5 if _dry else -1.0
	if x <= 0.0 or x >= 1.0:
		return [0.0, 0.0, 0.0]
	return [
		smoothstep(0.0, 0.22, x) * (1.0 - smoothstep(0.80, 1.0, x)),
		smoothstep(0.22, 0.34, x) * (1.0 - smoothstep(0.68, 0.78, x)),
		smoothstep(0.34, 0.48, x) * (1.0 - smoothstep(0.54, 0.68, x))]


func _advance_reload(delta: float) -> void:
	_reload_t += delta
	var t := _phase()
	var marks := [0.16, 0.74, 1.12]
	var names := ["mag_out", "mag_in", "slide"]
	while _reload_step < 3 and t >= marks[_reload_step]:
		if _reload_step < 2 or (_dry and not spec.get("bolt", false)):
			_play(names[_reload_step])
		if _reload_step == 2:
			_slide_locked = false
		_reload_step += 1
	if t >= RELOAD_TIME:
		ammo = mag_size
		reloading = false
		reloaded.emit(index)


## Время перезарядки в шкале, на которую расписаны движения.
func _phase() -> float:
	return _reload_t * RELOAD_TIME / spec.reload


## Насколько рукоятка взвода оттянута: только если магазин кончился совсем.
func _pull() -> float:
	if not reloading or not _dry or spec.holds_open or spec.get("bolt", false):
		return 0.0
	var t := _phase()
	return smoothstep(1.0, 1.1, t) if t < 1.12 else maxf(1.0 - (t - 1.12) / 0.04, 0.0)


func _animate(delta: float) -> void:
	# Затвор: резко назад, чуть мягче вперёд. Пустой магазин держит его открытым.
	var back := 0.0
	if _since_shot < 0.025:
		back = _since_shot / 0.025
	elif _slide_locked:
		back = 0.92
	elif _since_shot < 0.085:
		back = 1.0 - (_since_shot - 0.025) / 0.06
	var pull := _pull()
	var bolt := _bolt()
	if spec.get("bolt", false):
		back = bolt[2]
		_model.slide.rotation.z = bolt[1] * 1.05
		if bolt[1] > 0.05 and not _bolt_rang:
			_bolt_rang = true
			_play("bolt")
		elif bolt[0] == 0.0 and _since_shot > 1.0:
			_bolt_rang = false
		if _shell_due and bolt[2] > 0.6:
			_shell_due = false
			_eject()
	_model.slide.position.z = maxf(back, pull) * _model.travel
	_model.handle.position.z = pull * _model.travel
	_model.hammer.rotation.x = 0.5 * minf(back * 2.0, 1.0)
	_model.trigger.rotation.x = -0.3 * clampf(1.0 - _since_shot / 0.12, 0.0, 1.0)
	_flash.visible = _since_shot < 0.035 and _model.visible
	_flash_light.light_energy = 5.0 * clampf(1.0 - _since_shot / 0.06, 0.0, 1.0)
	_hand_flash.light_energy = _flash_light.light_energy * (0.0 if _aim > 0.5 else 0.12) # у глаза рамка прицела слепила бы бликами

	_kick *= exp(-13.0 * delta)
	# Коллиматор: стекло встаёт ровно против глаза, и ствол почти не качается.
	var eye := smoothstep(0.0, 1.0, _aim) if _model.sight != Vector3.ZERO else 0.0
	var loose := 1.0 - 0.88 * eye
	var pos: Vector3 = spec.hold.lerp(Vector3(0, 0, -EYE) - _model.sight, eye) + Vector3(0, 0.006 * loose, 0.038 * (1.0 - 0.5 * eye)) * _kick
	var rot := Vector3(0.17 * _kick * loose, 0.035 * (1.0 - eye), 0.05 * _kick_roll * _kick * loose)

	# Шаги, инерция поворота и приземление.
	var speed: float = player.horizontal_speed()
	var grounded: bool = player.is_on_floor()
	_bob += speed * delta * 1.05
	_bob_amount = lerpf(_bob_amount, minf(speed / 10.0, 1.2) if grounded else 0.0, 1.0 - exp(-10.0 * delta))
	pos += Vector3(sin(_bob) * 0.0045, -absf(cos(_bob)) * 0.005, 0) * _bob_amount * loose
	var look := Vector2(player.yaw, player.pitch)
	var turn := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y) / maxf(delta, 0.0001)
	_last_look = look
	_sway = _sway.lerp((turn * 0.006).limit_length(0.05), 1.0 - exp(-14.0 * delta))
	rot += Vector3(-_sway.y, -_sway.x, -_sway.x * 0.8) * loose
	_fall = lerpf(_fall, clampf(player.velocity.y * 0.0016, -0.014, 0.014), 1.0 - exp(-12.0 * delta))
	pos.y -= _fall * loose

	# Перезарядка: завалить, выбросить магазин, вставить новый, вернуть на место.
	_model.mag.visible = true
	_model.mag.position = Vector3.ZERO
	if reloading:
		var t := _phase()
		var long := _model.support != Vector3.ZERO
		var tilt := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(1.12, RELOAD_TIME, t))
		var bump := maxf(1.0 - absf(t - 0.78) / 0.09, 0.0)
		pos += (Vector3(-0.03, 0.055 + bump * 0.012, -0.03) if long else Vector3(-0.055, 0.095 + bump * 0.012, -0.02)) * tilt
		rot += (Vector3(0.26, 0.2, -0.42) if long else Vector3(0.32, 0.25, -0.5)) * tilt
		if t > 0.16 and t < 0.74:
			var drop := (t - 0.16) / 0.16
			var rise := clampf((t - 0.42) / 0.32, 0.0, 1.0)
			# Старый падает сам, новый приносит левая рука: сбоку снизу, под конец ровно вдоль рукояти.
			_model.mag.position = _model.mag_axis * (drop * drop * 0.16) if t < 0.42 else _mag_path(rise)
			_model.mag.visible = t < 0.36 or t > 0.42
	if eye == 0.0:
		pos = pos.lerp(Vector3(0.0, -0.075, -0.24), smoothstep(0.0, 1.0, _aim)) # оптика к глазу
	rot.z += 0.16 * bolt[0]
	rot.x += 0.05 * bolt[0]
	if _swap < 1.0: # ствол уходит вниз и поднимается новый
		var low := 1.0 - absf(smoothstep(0.0, 1.0, _swap) * 2.0 - 1.0)
		pos += Vector3(0.02, -0.26, 0.05) * low
		rot.x -= 0.7 * low
	position = pos
	rotation = rot
	_move_hands()


func _mag_path(k: float) -> Vector3:
	var far := pow(1.0 - smoothstep(0.0, 0.75, k), 1.5)
	return _model.mag_axis * (1.0 - k) * 0.12 + Vector3(-0.13, -0.17, 0.08) * far


## Палец жмёт на спуск, левая рука меняет магазин.
func _move_hands() -> void:
	var pull := clampf(1.0 - _since_shot / 0.12, 0.0, 1.0)
	var index: Array = Grip.CURLS.r.index.duplicate()
	index[1] += 0.16 * pull
	index[2] += 0.12 * pull
	_hands.bend("r", "index", index)
	var thumb: Array = Grip.CURLS.r.thumb.duplicate()
	var t := _phase() if reloading else 9.0
	var press := maxf(1.0 - absf(t - 0.12) / 0.1, 0.0) + maxf(1.0 - absf(t - 1.12) / 0.12, 0.0)
	thumb[1] += 0.35 * press # кнопка магазина, потом затвор
	_hands.bend("r", "thumb", thumb)
	var bolt := _bolt()
	var at_r := Grip.hand("r")
	if bolt[0] > 0.0: # правая рука уходит на рукоятку затвора и обратно
		var knob: Vector3 = _model.slide.transform * (Basis(Vector3.BACK, -0.55) * Vector3(0.050, 0, 0.066))
		at_r = at_r.interpolate_with(Grip.on_bolt(knob), bolt[0])
		for f: String in Hands.FINGERS:
			var curl := []
			for k in 4:
				curl.append(lerpf(Grip.CURLS.r[f][k], Grip.BOLT_CURLS[f][k], bolt[0]))
			_hands.bend("r", f, curl)
	_hands.place("r", at_r, Grip.ELBOW.r)

	var long := _model.support != Vector3.ZERO
	var home := Grip.fore(_model.support) if long else Grip.hand("l")
	var hold: Dictionary = Grip.LONG[spec.id] if long else Grip.CURLS.l
	var low := Transform3D(Grip.under_mag(_model.mag_base).basis, Grip.BELT)
	var at := home
	var open := 0.0 # 0 обычный хват, 1 ладонь под магазином
	if t < 0.42:
		open = smoothstep(0.0, 0.2, t)
		at = home.interpolate_with(low, smoothstep(0.04, 0.36, t))
	elif t < 0.86:
		open = 1.0
		var carry := Grip.under_mag(_model.mag_base + _model.mag.position + Vector3(0, 0.01, 0) * maxf(1.0 - absf(t - 0.78) / 0.09, 0.0))
		at = low.interpolate_with(carry, smoothstep(0.42, 0.5, t))
	elif t < RELOAD_TIME and _dry and not _model.charge.is_empty():
		# Кончился совсем: рука идёт к рукоятке взвода и только потом на место.
		var c: Dictionary = _model.charge
		var grab := Grip.touch(c.at + Vector3(0, 0, _pull() * _model.travel), c.palm, c.fingers)
		var out := Vector3(-0.06, 0.0, 0.0)
		if t < 1.12:
			var go := smoothstep(0.86, 1.0, t)
			at = Grip.under_mag(_model.mag_base).interpolate_with(grab, go)
			at.origin += out * sin(go * PI)
		else:
			var go := smoothstep(1.13, 1.42, t)
			at = grab.interpolate_with(home, go)
			at.origin += out * sin(go * PI)
		open = 1.0 - smoothstep(1.2, 1.42, t)
	elif t < RELOAD_TIME:
		var back := smoothstep(0.86, 1.2, t)
		open = 1.0 - smoothstep(0.95, 1.25, t)
		at = Grip.under_mag(_model.mag_base).interpolate_with(home, back)
		at.origin += Vector3(-0.055, -0.02, 0.0) * sin(back * PI) # обойти рукоять, а не сквозь неё
	_hands.place("l", at, Grip.ELBOW.long if long else Grip.ELBOW.l)
	for f: String in Hands.FINGERS:
		var curl := []
		for k in 4:
			curl.append(lerpf(hold[f][k], Grip.PALM_CURLS[f][k], open))
		_hands.bend("l", f, curl)


## Точка модели в мире. Оружие рисуется со своей перспективой,
## поэтому вспышка, трассер и гильза сдвигаются туда, где дуло видно на экране.
func _to_world(local: Vector3) -> Vector3:
	var cam: Camera3D = player.camera
	var v := transform * local
	var view := get_viewport().get_visible_rect().size
	var tan_v := tan(deg_to_rad(cam.fov) * 0.5) * view.y / view.x
	var k := tan_v / tan(deg_to_rad(Model.VIEW_FOV) * 0.5)
	return cam.global_transform * Vector3(v.x * k, v.y * k, v.z)


func _add_view_light(pos: Vector3, color: Color, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.light_specular = 0.4
	l.omni_range = 5.0 # далеко, чтобы перчатки у самой камеры не пересвечивало
	l.light_cull_mask = Model.VIEW_LAYER
	l.light_volumetric_fog_energy = 0.0
	player.camera.add_child.call_deferred(l)


func _make_flash() -> void:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
			var r := p.length()
			var ang := p.angle()
			var star := 0.5 + 0.22 * sin(ang * 5.0) + 0.16 * sin(ang * 8.0 + 1.3) + 0.1 * sin(ang * 13.0)
			var a := pow(clampf(1.0 - r / (0.45 + 0.5 * star), 0.0, 1.0), 1.7)
			img.set_pixel(x, y, Color(1.0, 0.55 + 0.45 * a, 0.2 + 0.7 * a * a, a))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.albedo_color = Color(3, 3, 3)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	Model.view_only(mat)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.13
	_flash = MeshInstance3D.new()
	_flash.mesh = quad
	_flash.material_override = mat
	_flash.layers = Model.VIEW_LAYER
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.7, 0.35)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 9.0
	_flash_light.light_cull_mask = 0xFFFFF & ~Model.VIEW_LAYER
	add_child(_flash_light)
	_hand_flash = OmniLight3D.new()
	_hand_flash.light_color = Color(1.0, 0.7, 0.35)
	_hand_flash.light_energy = 0.0
	_hand_flash.omni_range = 1.5
	_hand_flash.light_cull_mask = Model.VIEW_LAYER
	_hand_flash.light_volumetric_fog_energy = 0.0
	add_child(_hand_flash)


func _make_sounds() -> void:
	Sound.setup()
	var streams := {
		"hit": Synth.clicks([0.0], 2300.0, 60.0, 0.45),
		"head": Synth.clicks([0.0, 0.05], 3100.0, 38.0, 0.45),
		"kill": Synth.clicks([0.0, 0.07, 0.14], 1500.0, 26.0, 0.5),
		"dry": Synth.clicks([0.0], 1900.0, 130.0, 0.35),
		"bolt": Synth.clicks([0.0, 0.11, 0.30, 0.42], 980.0, 75.0, 0.55),
		"mag_out": Synth.clicks([0.0, 0.05], 900.0, 95.0, 0.4),
		"mag_in": Synth.clicks([0.0, 0.035], 620.0, 80.0, 0.6),
		"slide": Synth.clicks([0.0, 0.045], 1250.0, 70.0, 0.6),
	}
	for row: Dictionary in Arsenal.LIST:
		streams["shot_" + row.id] = Synth.shot(row.shot)
	for key: String in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[key]
		# Сигнал попадания не должен тонуть в эхе выстрела.
		p.bus = "Master" if key in ["hit", "head", "kill"] else Sound.SPACE
		p.max_polyphony = 6
		p.volume_db = -5.0 if key.begins_with("shot") else -9.0
		add_child(p)
		_sounds[key] = p


func _play(key: String, pitch := 1.0) -> void:
	_sounds[key].pitch_scale = pitch
	_sounds[key].play()
