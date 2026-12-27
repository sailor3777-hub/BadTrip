extends CharacterBody3D
## Чужой боец на экране игрока: бот или человек. Повторяет снимки с сервера, сам ничего не решает.

const Body = preload("res://enemies/gunner_body.gd")
const Gunner = preload("res://enemies/gunner.gd")
const Sound = preload("res://core/sound.gd")
const Pack = preload("res://net/pack.gd")

var life := 0
var human := false
var kind := Body.Kind.GUNNER
var alive := true
var dead: bool:
	get: return not alive
var color := Color.WHITE
var crouched: bool:
	get: return _body.crouch > 0.5
var parts := {}

var _body := Body.new()
var _dead_t := 0.0
var _charge := 0.0
var _aiming := false
var _row := {}
var _voice := {}


func _ready() -> void:
	add_to_group("fighters") # перед ними открываются ворота
	collision_layer = Gunner.BODY_LAYER
	collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 0.36
	shape.height = 1.7
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.85
	add_child(col)
	add_child(_body)
	_body.kind = kind
	_body.color = color
	_body.setup(self, _row.get("yaw", 0.0))
	parts = _body.parts
	_voice = Gunner.make_voice(self)
	Gunner.add_steps(self, _body)
	reset_physics_interpolation()


## Место из снимков на этот миг.
func show_row(row: Dictionary) -> void:
	_row = row
	position = row.pos
	velocity = row.vel


func _physics_process(delta: float) -> void:
	if not alive:
		_dead_t += delta
		_body.fade(clampf((_dead_t - Gunner.CORPSE_TIME) / 1.5 + 1.0, 0.0, 1.0))
		if _dead_t > Gunner.CORPSE_TIME:
			queue_free()
		return
	if _row.is_empty():
		return
	var aiming: bool = _row.flags & Pack.AIM != 0
	_body.crouch = move_toward(_body.crouch, 1.0 if _row.flags & Pack.CROUCH != 0 else 0.0, delta * 8.0)
	_body.lean = _row.lean
	_body.pose(delta, _row.vel, _row.yaw, _row.aim if aiming else Vector3.INF, _row.charge)
	if not human:
		if aiming and not _aiming:
			say("alert")
		if _row.charge > 0.0 and _charge <= 0.0:
			say("charge")
	_aiming = aiming
	_charge = _row.charge


func head_point() -> Vector3:
	return parts.head.global_position


func muzzle() -> Vector3:
	return _body.muzzle()


func kick() -> void:
	_body.kick()


func flinch(part: String, dir: Vector3) -> void:
	if alive and parts.has(part):
		_body.flinch(part, dir)


## Своя пуля долетела на нашем экране: искры рисует оружие, а попал ли, решит сервер.
func hit_part(part: RigidBody3D, _damage: float, pos: Vector3, dir: Vector3, _by: Node3D = null) -> String:
	if not alive:
		part.apply_impulse(dir * part.mass * 3.5, pos - part.global_position)
	return ""


func fall(part: String, pos: Vector3, dir: Vector3) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	# Точка попадания пришла по часам сервера, тело здесь чуть в другом месте.
	var body: RigidBody3D = parts.get(part, parts.chest)
	_body.fall(body, body.global_position + (pos - body.global_position).limit_length(0.15), dir, velocity)
	velocity = Vector3.ZERO
	say("death")


func say(key: String, pitch := 1.0) -> void:
	var own: float = Gunner.SPECS[kind].voice if kind < Gunner.SPECS.size() else 1.0 # боец может быть только для людей
	Sound.play(_voice[key], pitch * own)


func play_shot(stream: AudioStream) -> void:
	if not _voice.has(stream):
		var a := AudioStreamPlayer3D.new()
		a.stream = stream
		a.unit_size = 12.0
		a.max_polyphony = 4
		a.position.y = 1.4
		add_child(a)
		_voice[stream] = a
	Sound.play(_voice[stream])
