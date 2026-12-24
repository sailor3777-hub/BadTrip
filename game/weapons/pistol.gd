extends Node3D
## 9-мм пистолет. Один щелчок, один выстрел. Пуля летит туда, где прицел.

signal target_hit(kind: String) ## "hit", "head" или "kill"

signal fired

const Model = preload("res://weapons/beretta_model.gd")
const Fx = preload("res://weapons/bullet_fx.gd")
const Synth = preload("res://core/synth.gd")

const MAG_SIZE := 15
const FIRE_INTERVAL := 0.11
const CLICK_BUFFER := 0.12 # щелчок чуть раньше срока не теряется
const RANGE := 300.0
const DAMAGE := 25.0
const RELOAD_TIME := 1.45
const HOLD := Vector3(0.068, -0.066, -0.27)

var player: CharacterBody3D
var ammo := MAG_SIZE
var reloading := false
var fx: Fx

var _model: Model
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
var _sounds := {}


func _ready() -> void:
	_model = Model.new()
	add_child(_model)
	fx = Fx.new()
	player.get_parent().add_child.call_deferred(fx)
	_add_view_light(Vector3(-0.45, 0.35, 0.2), Color(1.0, 0.95, 0.88), 3.2)
	_add_view_light(Vector3(0.05, 0.6, -0.55), Color(0.75, 0.8, 1.0), 3.0)
	_add_view_light(Vector3(0.5, 0.1, -0.5), Color(0.3, 0.95, 1.0), 0.8)
	_make_flash()
	_make_sounds()


func _unhandled_input(event: InputEvent) -> void:
	if not player.mouse_look or player.dead: # открыто меню или убит
		return
	if event.is_action_pressed("fire"):
		pull_trigger()
	elif event.is_action_pressed("reload"):
		start_reload()


func pull_trigger() -> void:
	_click = CLICK_BUFFER


func refill() -> void:
	ammo = MAG_SIZE
	reloading = false
	_slide_locked = false
	_click = 0.0


func start_reload() -> void:
	if not reloading and ammo < MAG_SIZE:
		reloading = true
		_reload_t = 0.0
		_reload_step = 0


func _process(delta: float) -> void:
	visible = not player.dead
	if player.dead:
		_flash_light.light_energy = 0.0
		return
	_cooldown -= delta
	_since_shot += delta
	_bloom = maxf(_bloom - 5.0 * delta, 0.0)
	if _click > 0.0:
		if _cooldown <= 0.0 and not reloading:
			_click = 0.0
			if ammo > 0:
				_fire()
			else:
				_play("dry")
				start_reload()
		_click -= delta
	if reloading:
		_advance_reload(delta)
	_animate(delta)


func _fire() -> void:
	ammo -= 1
	_cooldown = FIRE_INTERVAL
	_since_shot = 0.0
	_slide_locked = ammo == 0

	var cam: Camera3D = player.camera
	var spread := deg_to_rad((0.08 + _bloom) * float(Tuning.values.pistol_spread) / 100.0)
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
			fx.sparks(hit.position, hit.normal)
			var kind: String = hit.collider.take_hit(DAMAGE, hit.position, dir)
			if kind != "":
				_play(kind)
				target_hit.emit(kind)
		else:
			fx.impact(hit.position, hit.normal)
	var muzzle := _to_world(Model.MUZZLE)
	fx.tracer(muzzle, to)
	var side := cam.global_basis
	fx.eject(
		Transform3D(side * Basis(Vector3.RIGHT, PI / 2), _to_world(Model.EJECT)),
		player.velocity + side * Vector3(randf_range(1.8, 2.6), randf_range(1.6, 2.4), randf_range(0.0, 0.7)), player)

	var recoil := float(Tuning.values.pistol_recoil) / 100.0
	player.recoil += Vector2(deg_to_rad(1.25), deg_to_rad(randf_range(-0.3, 0.3))) * recoil
	_bloom = minf(_bloom + 0.55, 2.4)
	_kick = minf(_kick + 1.0, 1.6)
	_kick_roll = randf_range(-1.0, 1.0)
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.2)
	_flash_light.global_position = muzzle
	_play("shot", randf_range(0.96, 1.04))
	fired.emit()


func _advance_reload(delta: float) -> void:
	_reload_t += delta
	var marks := [0.16, 0.74, 1.12]
	var names := ["mag_out", "mag_in", "slide"]
	while _reload_step < 3 and _reload_t >= marks[_reload_step]:
		if _reload_step < 2 or _slide_locked:
			_play(names[_reload_step])
		if _reload_step == 2:
			_slide_locked = false
		_reload_step += 1
	if _reload_t >= RELOAD_TIME:
		ammo = MAG_SIZE
		reloading = false


func _animate(delta: float) -> void:
	# Затвор: резко назад, чуть мягче вперёд. Пустой магазин держит его открытым.
	var back := 0.0
	if _since_shot < 0.025:
		back = _since_shot / 0.025
	elif _slide_locked:
		back = 0.92
	elif _since_shot < 0.085:
		back = 1.0 - (_since_shot - 0.025) / 0.06
	_model.slide.position.z = back * Model.SLIDE_TRAVEL
	_model.hammer.rotation.x = 0.5 * minf(back * 2.0, 1.0)
	_model.trigger.rotation.x = -0.3 * clampf(1.0 - _since_shot / 0.12, 0.0, 1.0)
	_flash.visible = _since_shot < 0.035
	_flash_light.light_energy = 5.0 * clampf(1.0 - _since_shot / 0.06, 0.0, 1.0)

	_kick *= exp(-13.0 * delta)
	var pos := HOLD + Vector3(0, 0.006, 0.038) * _kick
	var rot := Vector3(0.17 * _kick, 0.035, 0.05 * _kick_roll * _kick)

	# Шаги, инерция поворота и приземление.
	var speed: float = player.horizontal_speed()
	var grounded: bool = player.is_on_floor()
	_bob += speed * delta * 1.05
	_bob_amount = lerpf(_bob_amount, minf(speed / 10.0, 1.2) if grounded else 0.0, 1.0 - exp(-10.0 * delta))
	pos += Vector3(sin(_bob) * 0.0045, -absf(cos(_bob)) * 0.005, 0) * _bob_amount
	var look := Vector2(player.yaw, player.pitch)
	var turn := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y) / maxf(delta, 0.0001)
	_last_look = look
	_sway = _sway.lerp((turn * 0.006).limit_length(0.05), 1.0 - exp(-14.0 * delta))
	rot += Vector3(-_sway.y, -_sway.x, -_sway.x * 0.8)
	_fall = lerpf(_fall, clampf(player.velocity.y * 0.0016, -0.014, 0.014), 1.0 - exp(-12.0 * delta))
	pos.y -= _fall

	# Перезарядка: завалить, выбросить магазин, вставить новый, вернуть на место.
	_model.mag.visible = true
	_model.mag.position = Vector3.ZERO
	if reloading:
		var t := _reload_t
		var tilt := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(1.12, RELOAD_TIME, t))
		var bump := maxf(1.0 - absf(t - 0.78) / 0.09, 0.0)
		pos += Vector3(-0.02, 0.045 + bump * 0.012, 0.0) * tilt
		rot += Vector3(0.32, 0.25, -0.5) * tilt
		if t > 0.16 and t < 0.74:
			var drop := (t - 0.16) / 0.16
			var rise := clampf((t - 0.5) / 0.24, 0.0, 1.0)
			_model.mag.position = Model.MAG_AXIS * (drop * drop * 0.16 if t < 0.42 else (1.0 - rise) * 0.2)
			_model.mag.visible = t < 0.36 or t > 0.5
	position = pos
	rotation = rot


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
	l.omni_range = 2.0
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
	_flash.position = Model.MUZZLE + Vector3(0, 0, -0.012)
	_flash.visible = false
	_model.add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.7, 0.35)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 9.0
	add_child(_flash_light)


func _make_sounds() -> void:
	if AudioServer.get_bus_index("Guns") < 0:
		var bus := AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, "Guns")
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.65
		rev.damping = 0.6
		rev.wet = 0.16
		AudioServer.add_bus_effect(bus, rev)
	var streams := {
		"shot": Synth.shot(),
		"hit": Synth.clicks([0.0], 2300.0, 60.0, 0.45),
		"head": Synth.clicks([0.0, 0.05], 3100.0, 38.0, 0.45),
		"kill": Synth.clicks([0.0, 0.07, 0.14], 1500.0, 26.0, 0.5),
		"dry": Synth.clicks([0.0], 1900.0, 130.0, 0.35),
		"mag_out": Synth.clicks([0.0, 0.05], 900.0, 95.0, 0.4),
		"mag_in": Synth.clicks([0.0, 0.035], 620.0, 80.0, 0.6),
		"slide": Synth.clicks([0.0, 0.045], 1250.0, 70.0, 0.6),
	}
	for key: String in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[key]
		# Сигнал попадания не должен тонуть в эхе выстрела.
		p.bus = "Master" if key in ["hit", "head", "kill"] else "Guns"
		p.max_polyphony = 6
		p.volume_db = -5.0 if key == "shot" else -9.0
		add_child(p)
		_sounds[key] = p


func _play(key: String, pitch := 1.0) -> void:
	_sounds[key].pitch_scale = pitch
	_sounds[key].play()
