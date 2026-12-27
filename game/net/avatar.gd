extends CharacterBody3D
## Живой игрок на сервере: тело, в которое целятся боты и другие люди. Двигает его клиент, здоровье считает сервер.

signal died
signal hurt(amount: float, from: Vector3)
signal healed
signal struck(part: String, dir: Vector3)

const Body = preload("res://enemies/gunner_body.gd")
const Gunner = preload("res://enemies/gunner.gd")
const MAX_HEALTH := 100.0
const BOLT_DAMAGE := 10.0 # лазер бота ранит человека так же, как в одиночной игре
const GUESS := 0.05 # сек: сколько вести тело по инерции, пока нет свежего пакета

var kind := Body.Kind.GUNNER # внешность, задать до добавления в сцену
var alive := true
var dead: bool:
	get: return not alive
var health := MAX_HEALTH
var killer: Node3D
var fatal := [] # [часть, точка, направление] смертельного попадания
var parts := {}
var yaw := 0.0
var pitch := 0.0
var lean := 0.0
var crouched := false
var gun := 0
var spot := Vector3.ZERO # последнее место от клиента
var spot_age := 0.0

var _body := Body.new()


func _ready() -> void:
	add_to_group("enemies") # боты выбирают противника отсюда
	add_to_group("player") # а аптечки отсюда
	add_to_group("fighters") # а ворота отсюда
	collision_layer = Gunner.BODY_LAYER
	collision_mask = 1
	var shape := CylinderShape3D.new()
	shape.radius = 0.36
	shape.height = 1.1
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.6
	add_child(col)
	add_child(_body)
	_body.kind = kind
	_body.setup(self, yaw)
	parts = _body.parts
	spot = global_position


func apply(s: Dictionary) -> void:
	spot = s.pos
	spot_age = 0.0
	velocity = s.vel
	yaw = s.yaw
	pitch = clampf(s.pitch, -1.55, 1.55)
	lean = clampf(s.lean, -1.2, 1.2)
	crouched = s.crouch
	gun = s.gun


func aim_point() -> Vector3:
	return eye() + Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD * 20.0


func eye() -> Vector3:
	return global_position + Vector3.UP * (1.0 if crouched else 1.6) + Basis(Vector3.UP, yaw).x * lean


func _physics_process(delta: float) -> void:
	if not alive:
		return
	# Пакеты приходят неровно: едем по скорости и мягко подтягиваемся туда, где игрок на самом деле.
	var goal := spot + velocity * minf(spot_age, GUESS)
	var guess := global_position + velocity * delta
	global_position = goal if guess.distance_to(goal) > 1.5 else guess.lerp(goal, 1.0 - exp(-25.0 * delta))
	spot_age += delta
	if spot_age > 0.5: # связь пропала: стоим
		velocity = Vector3.ZERO
	_body.crouch = move_toward(_body.crouch, 1.0 if crouched else 0.0, delta * 8.0)
	_body.lean = lean
	_body.pose(delta, velocity, yaw, aim_point(), 0.0)


func head_point() -> Vector3:
	return parts.head.global_position


func hear(_who: Node3D) -> void:
	pass # уши у человека свои


func hit_part(part: RigidBody3D, damage: float, pos: Vector3, dir: Vector3, by: Node3D = null) -> String:
	if not alive:
		return ""
	var amount: float = BOLT_DAMAGE if by is Gunner else damage * part.damage_scale
	health = maxf(health - amount, 0.0)
	struck.emit(String(part.name), dir)
	hurt.emit(amount, by.global_position if is_instance_valid(by) else pos - dir * 5.0)
	if health <= 0.0:
		killer = by
		fatal = [String(part.name), pos, dir]
		alive = false
		collision_layer = 0
		for p: RigidBody3D in parts.values():
			p.collision_layer = 0
		died.emit()
		return "kill"
	return "head" if part.name == "head" else "hit"


func heal(amount: float) -> bool:
	if not alive or health >= MAX_HEALTH:
		return false
	health = minf(health + amount, MAX_HEALTH)
	healed.emit()
	return true
