extends Node3D
## Тело стрелка: скелет, анимации, зоны попаданий и падение на суставах.
## Мозги живут в gunner.gd, сюда приходят только скорость, поворот и точка прицеливания.

const Kit = preload("res://weapons/mesh_kit.gd")
enum Kind { GUNNER, OPTIMUS, SPETSNAZ, KIBORG_BLACK, KIBORG_WHITE, COWGIRL }
const MODELS := [preload("res://enemies/model/gunner.scn"), preload("res://enemies/model/optimus.scn"), preload("res://enemies/model/spetsnaz.scn"),
	preload("res://enemies/model/kiborg.scn"), preload("res://enemies/model/kiborg.scn"), preload("res://enemies/model/cowgirl.scn")]
# Имя и вид для окна «ПЕРСОНАЖ», по порядку Kind. Новому бойцу нужны строка здесь и модель выше.
const LOOKS := [
	["СТРЕЛОК", "Тёмный костюм с сиреневой бронёй, в стыках тлеют огни."],
	["ОПТИМУС", "Белый робот с чёрным стеклянным лицом."],
	["СПЕЦНАЗОВЕЦ", "Весь в чёрном: балаклава, шлем, бронежилет с подсумками."],
	["КИБОРГ", "Девушка-машина в чёрном: горящий глаз, суставы, светящиеся швы."],
	["КИБОРГ БЕЛАЯ", "Та же машина в белом костюме, волосы светлые."],
	["КОВБОЙША", "Клетчатая рубашка, джинсы, сапоги и шляпа."],
]
const SKIN := preload("res://enemies/gunner_skin.gdshader")

const HIT_LAYER := 4 # эти части видят только пули
const DEBRIS_LAYER := 2
const WALK_CYCLE := 1.333 # метров за два шага в анимации шага
const JOG_CYCLE := 5.37 # то же в анимации бега
const SQUAT := 0.58 # на сколько ниже голова в приседе
const FLESH := Color(1.0, 0.16, 0.05)
const CHARGED := Color(1.0, 0.75, 0.35)

# имя, кость, до какой кости, радиус, урон, масса
# Руки в стойке закрывают грудь, поэтому урон по ним такой же, как по корпусу.
const PARTS := [
	["pelvis", "pelvis", "spine_01", 0.14, 1.0, 11.0],
	["belly", "spine_01", "spine_03", 0.135, 1.0, 11.0],
	["chest", "spine_03", "neck_01", 0.165, 1.0, 18.0],
	["head", "Head", "", 0.115, 4.0, 5.0],
	["arm_l", "upperarm_l", "lowerarm_l", 0.062, 1.0, 3.0],
	["hand_l", "lowerarm_l", "hand_l", 0.052, 1.0, 2.5],
	["arm_r", "upperarm_r", "lowerarm_r", 0.062, 1.0, 3.0],
	["hand_r", "lowerarm_r", "hand_r", 0.052, 1.0, 2.5],
	["thigh_l", "thigh_l", "calf_l", 0.085, 0.6, 8.0],
	["shin_l", "calf_l", "foot_l", 0.066, 0.6, 4.5],
	["foot_l", "foot_l", "ball_l", 0.05, 0.6, 1.5],
	["thigh_r", "thigh_r", "calf_r", 0.085, 0.6, 8.0],
	["shin_r", "calf_r", "foot_r", 0.066, 0.6, 4.5],
	["foot_r", "foot_r", "ball_r", 0.05, 0.6, 1.5],
]
# ребёнок, родитель, куда в среднем смотрит (в позе покоя), размах, скручивание
const CONES := [
	["belly", "pelvis", Vector3(0, 1, 0.15), 22.0, 15.0],
	["chest", "belly", Vector3(0, 1, 0.1), 18.0, 15.0],
	["head", "chest", Vector3(0, 1, 0.1), 38.0, 40.0],
	["arm_l", "chest", Vector3(0.65, -0.55, 0.5), 78.0, 45.0],
	["arm_r", "chest", Vector3(-0.65, -0.55, 0.5), 78.0, 45.0],
	["thigh_l", "pelvis", Vector3(0.22, -1, 0.55), 48.0, 18.0],
	["thigh_r", "pelvis", Vector3(-0.22, -1, 0.55), 48.0, 18.0],
	["foot_l", "shin_l", Vector3.ZERO, 22.0, 8.0],
	["foot_r", "shin_r", Vector3.ZERO, 22.0, 8.0],
]
# ребёнок, родитель, ось сгиба в позе покоя, наибольший сгиб
const HINGES := [
	["shin_l", "thigh_l", Vector3(1, 0, 0), 135.0],
	["shin_r", "thigh_r", Vector3(1, 0, 0), 135.0],
	["hand_l", "arm_l", Vector3(0, -1, 0), 140.0],
	["hand_r", "arm_r", Vector3(0, 1, 0), 140.0],
]

const TURNED := ["pelvis", "spine_01", "spine_02", "spine_03", "Head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r",
	"thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]

var kind := Kind.GUNNER # чья внешность, задать до setup
var color := FLESH # цвет огней, пока не стреляет
var crouch := 0.0 # 0 стоит, 1 сидит: только у живых игроков
var lean := 0.0 # вынос головы вбок, м
var parts := {}
var skeleton: Skeleton3D
var gun := Node3D.new()
var twist := 0.0 # на сколько таз и ноги повёрнуты относительно взгляда
var phase := 0.0 # 0..1, два шага

var _owner: Node3D
var _tree: AnimationTree
var _mesh: MeshInstance3D
var _gun_meshes: Array[MeshInstance3D] = []
var _tip := Node3D.new()
var _bones := {}
var _rests := {} # часть -> положение относительно кости
var _feet := 0.0 # куда смотрят ступни в мире
var _stepping := false
var _backward := false
var _plants := {"l": {on = false, at = Vector3.ZERO, off = Vector3.ZERO}, "r": {on = false, at = Vector3.ZERO, off = Vector3.ZERO}}
var _moving := 0.0
var _gait := 0.0
var _shuffle := 0.0
var _lean := Vector3.ZERO
var _was_velocity := Vector3.ZERO
var _last_aim := Vector3.INF
var _look := Vector2.ZERO
var _raise := 0.0
var _kick := 0.0
var _flash := 0.0
var _bend := {} # кость -> [отклонение, скорость], пружины от попаданий
var _dead := false
var _joints: Array[RID] = []
var _gun_body: RigidBody3D

static var _mats := {} # внешность -> материалы костюма, суставов, пластин
static var _gun_parts := []


## Вид из файла или из сети: чужому числу не верим, незнакомый вид это стрелок.
static func known(v: Variant) -> int:
	return v if v is int and v >= 0 and v < MODELS.size() else Kind.GUNNER


func setup(owner_body: Node3D, yaw: float) -> void:
	_owner = owner_body
	_feet = yaw
	var scene: Node3D = MODELS[kind].instantiate()
	add_child(scene)
	skeleton = scene.get_node("Skeleton3D")
	_mesh = skeleton.get_node("Body")
	# У девушек свои картинки и материалы лежат в самой модели. Киборгов две раскраски на одну модель.
	var own := kind == Kind.COWGIRL
	if not own and not _mats.has(kind):
		_mats[kind] = []
		for i in (_mesh.mesh.get_surface_count() if kind >= Kind.KIBORG_BLACK else 3):
			var m: ShaderMaterial
			if kind >= Kind.KIBORG_BLACK:
				m = _mesh.mesh.surface_get_material(i).duplicate()
			else:
				m = ShaderMaterial.new()
				m.shader = SKIN
				m.set_shader_parameter("part", i)
			m.set_shader_parameter("look", kind)
			_mats[kind].append(m)
	if not own:
		for i in _mats[kind].size():
			_mesh.set_surface_override_material(i, _mats[kind][i])
	for i in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i
	var grip: Dictionary = scene.get_meta("grip")
	for bone: String in grip:
		skeleton.set_bone_pose_rotation(_bones[bone], grip[bone])
	for bone: String in ["spine_02", "spine_03", "Head", "upperarm_l", "upperarm_r", "thigh_l", "thigh_r", "calf_l", "calf_r"]:
		_bend[bone] = [Vector3.ZERO, Vector3.ZERO]
	_build_tree(scene.get_node("AnimationPlayer"))
	_build_gun()
	for row: Array in PARTS:
		_add_part(row)
	pose(0.0, Vector3.ZERO, yaw, Vector3.INF, 0.0)


# --- Живой ---

func pose(delta: float, velocity: Vector3, yaw: float, aim: Vector3, charge: float) -> void:
	rotation.y = yaw + PI # модель смотрит в +Z
	var speed := Vector2(velocity.x, velocity.z).length()
	_moving = move_toward(_moving, clampf(speed / 0.8, 0.0, 1.0), delta * 7.0)
	var gait := _steer_legs(delta, velocity, speed, yaw)
	_raise = move_toward(_raise, 1.0 if aim.is_finite() else 0.0, delta * 5.0)

	_tree["parameters/walk_seek/seek_request"] = phase * 1.33333
	_tree["parameters/jog_seek/seek_request"] = phase * 0.93333
	_tree["parameters/gait/blend_amount"] = gait
	_tree["parameters/stand/blend_amount"] = _raise
	_tree["parameters/legs/blend_amount"] = maxf(_moving, _shuffle)
	_tree["parameters/upper/blend_amount"] = _raise
	for bone: String in TURNED: # у кого в анимации нет своей дорожки, тот иначе копил бы повороты
		skeleton.reset_bone_pose(_bones[bone])
	_tree.advance(delta)

	# Таз и бёдра идут туда, куда идёт тело, плечи остаются к цели.
	_turn("pelvis", Quaternion(Vector3.UP, twist * 0.5))
	for s: String in ["l", "r"]:
		_turn("thigh_" + s, Quaternion(Vector3.UP, twist * 0.5))
		_turn("foot_" + s, Quaternion(Vector3.UP, -twist * 0.25 * _moving))
	_plant_feet(delta, speed > 0.3 or _moving == 0.0)
	position.y = -SQUAT * crouch
	if crouch > 0.0:
		for s: String in ["l", "r"]:
			_reach_foot(s, Vector3.UP * SQUAT * crouch)
	_turn("spine_01", Quaternion(Vector3.UP, -twist * 0.25))
	if lean != 0.0:
		_turn("spine_01", Quaternion(Vector3.BACK, asin(clampf(lean / 0.75, -0.9, 0.9))))
	_lean_into(delta, velocity)
	_turn("spine_02", Quaternion(Vector3.UP, -twist * 0.25))
	if aim.is_finite():
		_last_aim = aim
	_aim_at(_track(delta)) # пока руки опускаются, ствол плавно уходит с прежней цели
	_spring(delta)
	_kick = maxf(_kick - delta * 9.0, 0.0)
	if _kick > 0.0:
		_turn("lowerarm_r", Quaternion(Vector3.RIGHT, -0.16 * _kick))
		_turn("lowerarm_l", Quaternion(Vector3.RIGHT, -0.16 * _kick))

	gun.transform = skeleton.get_bone_global_pose(_bones.hand_r) * _rests.gun
	for part_name: String in parts:
		parts[part_name].global_transform = skeleton.global_transform * _part_pose(part_name)

	_flash = maxf(_flash - delta * 7.0, 0.0)
	_mesh.set_instance_shader_parameter("flash", _flash)
	_show_glow(color.lerp(CHARGED, charge), 1.1 + 1.1 * _raise + charge * 5.0)


## Пятится: шаги в анимации идут задом наперёд.
func backward() -> bool:
	return _backward


## Поворачивает ноги по ходу и двигает шаг ровно на пройденный путь.
func _steer_legs(delta: float, velocity: Vector3, speed: float, yaw: float) -> float:
	# Скорость об стену обрывается за кадр, а походка меняется плавно.
	_gait = move_toward(_gait, pow(clampf((speed - 1.3) / 4.2, 0.0, 1.0), 0.7) * 0.65, delta * 3.5)
	if speed > 0.3:
		_stepping = false
		var ahead := wrapf(atan2(-velocity.x, -velocity.z) - yaw, -PI, PI)
		var behind := wrapf(ahead + PI, -PI, PI)
		# Идти вперёд или пятиться: что ближе к нынешнему развороту ног. Поэтому при смене
		# стрейфа враг переступает обратно, а не прокручивает ноги на пол-оборота.
		var front_cost := absf(ahead - twist) + (0.5 if _backward else 0.0) + (9.0 if absf(ahead) > 2.0 else 0.0)
		var back_cost := absf(behind - twist) + (0.0 if _backward else 0.5) + (9.0 if absf(behind) > 2.0 or absf(ahead) < 1.0 else 0.0)
		_backward = back_cost < front_cost
		var want := behind if _backward else ahead
		twist += clampf((want - twist) * (1.0 - exp(-12.0 * delta)), -9.0 * delta, 9.0 * delta)
		_feet = yaw + twist
		phase += (-1.0 if _backward else 1.0) * speed * delta / lerpf(WALK_CYCLE, JOG_CYCLE, _gait)
	else:
		# Стоит: ступни на месте, пока тело не отвернётся слишком далеко, потом переступает.
		twist = wrapf(_feet - yaw, -PI, PI)
		if absf(twist) > 0.85:
			_stepping = true
		if _stepping:
			_feet = rotate_toward(_feet, yaw, delta * clampf(absf(twist) * 9.0, 5.0, 9.0))
			twist = wrapf(_feet - yaw, -PI, PI)
			phase += delta * 1.7
			_stepping = absf(twist) > 0.04
	phase = fposmod(phase, 1.0)
	_shuffle = move_toward(_shuffle, 0.45 if _stepping else 0.0, delta * 3.0)
	return _gait


## Корпус наклоняется в сторону разгона и откидывается при торможении.
func _lean_into(delta: float, velocity: Vector3) -> void:
	if delta <= 0.0:
		return
	var push := (velocity - _was_velocity) / delta
	_was_velocity = velocity
	push.y = 0.0
	_lean = _lean.lerp((skeleton.global_basis.inverse() * push * 0.011).limit_length(0.24), 1.0 - exp(-9.0 * delta))
	var a := _lean.length()
	if a > 0.003:
		_turn("spine_01", Quaternion(Vector3.UP.cross(_lean / a).normalized(), a))


## Ступня, вставшая на пол, держится за своё место, пока анимация её не поднимет.
func _plant_feet(delta: float, settled: bool) -> void:
	var world := skeleton.global_transform
	for s: String in _plants:
		var plant: Dictionary = _plants[s]
		var ball := skeleton.get_bone_global_pose(_bones["ball_" + s]).origin
		var at := world * ball
		var on: bool = ball.y < (0.045 if plant.on else 0.03) and settled # при остановке ноги сами встают в стойку
		if on and plant.on:
			var need := Vector3(plant.at.x - at.x, 0, plant.at.z - at.z)
			on = need.length() < 0.2 # толкнули или телепорт: отпустить и переставить
			if on:
				plant.off = need
		elif on:
			plant.at = at + plant.off
		if not on:
			plant.off *= exp(-16.0 * delta)
		plant.on = on
		if plant.off.length_squared() > 1e-6:
			_reach_foot(s, world.basis.inverse() * plant.off)


## Сдвигает щиколотку на shift, сгибая колено и бедро. Сама ступня не поворачивается.
func _reach_foot(s: String, shift: Vector3) -> void:
	var foot: int = _bones["foot_" + s]
	var keep := skeleton.get_bone_global_pose(foot)
	var hip := skeleton.get_bone_global_pose(_bones["thigh_" + s]).origin
	var knee := skeleton.get_bone_global_pose(_bones["calf_" + s]).origin
	var goal := keep.origin + shift
	var a := hip.distance_to(knee)
	var b := knee.distance_to(keep.origin)
	var d := clampf(hip.distance_to(goal), 0.2, a + b - 0.002)
	var axis := skeleton.get_bone_global_pose(_bones["calf_" + s]).basis.x.normalized() # колено гнётся только в одну сторону
	var want := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	_turn("calf_" + s, Quaternion(axis, want - (knee - hip).angle_to(keep.origin - knee)))
	_turn("thigh_" + s, _arc(skeleton.get_bone_global_pose(foot).origin - hip, goal - hip, 1.0, 1.0))
	var now := skeleton.get_bone_global_pose(foot).basis.get_rotation_quaternion()
	_turn("foot_" + s, (keep.basis.get_rotation_quaternion() * now.inverse()).normalized())


## Куда смотрит ствол сейчас: догоняет цель с человеческой скоростью и не выворачивается за спину.
func _track(delta: float) -> Vector3:
	if not _last_aim.is_finite():
		return Vector3.INF
	var chest := skeleton.global_transform * Vector3(0, 1.42, 0)
	var to := skeleton.global_basis.inverse() * (_last_aim - chest)
	var want := Vector2(clampf(atan2(to.x, to.z), -1.0, 1.0), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.1, 1.1))
	if _raise <= 0.0:
		_look = want.limit_length(0.3)
	_look += ((want - _look) * (1.0 - exp(-22.0 * delta))).limit_length(9.0 * delta)
	var dir := Vector3(sin(_look.x) * cos(_look.y), sin(_look.y), cos(_look.x) * cos(_look.y))
	return chest + skeleton.global_basis * dir * maxf(to.length(), 1.5)


func _aim_at(aim: Vector3) -> void:
	if _raise <= 0.0 or not aim.is_finite():
		return
	var to := skeleton.global_transform.affine_inverse() * aim
	# Поправку раскладываем по позвоночнику, чтобы спина гнулась, а не ломалась.
	var share := {"spine_01": 0.3, "spine_02": 0.5, "spine_03": 1.0}
	for bone: String in share:
		var hand := skeleton.get_bone_global_pose(_bones.hand_r) * (_rests.gun as Transform3D)
		_turn(bone, _arc(-hand.basis.z, to - hand * _tip.position, share[bone] * _raise, 1.2))
	var head := skeleton.get_bone_global_pose(_bones.Head)
	_turn("Head", _arc(head.basis.z, to - head.origin, _raise, 0.9))


## Часть кратчайшего поворота от a к b.
static func _arc(a: Vector3, b: Vector3, share: float, limit: float) -> Quaternion:
	var axis := a.cross(b)
	if axis.length_squared() < 1e-9:
		return Quaternion.IDENTITY
	return Quaternion(axis.normalized(), minf(a.angle_to(b), limit) * share)


## Поворот кости вокруг оси скелета, дочерние кости едут следом.
func _turn(bone: String, q: Quaternion) -> void:
	var i: int = _bones[bone]
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(i)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(i, (parent.inverse() * q * parent * skeleton.get_bone_pose_rotation(i)).normalized())


func _spring(delta: float) -> void:
	for bone: String in _bend:
		var s: Array = _bend[bone]
		s[1] += (-s[0] * 260.0 - s[1] * 19.0) * delta
		s[0] = (s[0] + s[1] * delta).limit_length(0.7)
		var a: float = s[0].length()
		if a > 0.002:
			_turn(bone, Quaternion(s[0] / a, a))


## Толчок от пули: тело дёргается в ту сторону, куда она летела.
func flinch(part_name: String, dir: Vector3) -> void:
	_flash = 1.0
	var local := skeleton.global_basis.inverse() * dir
	var tip := Vector3.UP.cross(local) # верх уходит по направлению пули
	match part_name:
		"head":
			_bend.Head[1] += tip * 15.0
			_bend.spine_03[1] += tip * 5.0
		"chest", "belly", "pelvis":
			_bend.spine_03[1] += tip * 6.5
			_bend.spine_02[1] += tip * 5.0
			_bend.Head[1] -= tip * 4.0
		"arm_l", "hand_l", "arm_r", "hand_r":
			_bend["upperarm" + part_name.right(2)][1] -= tip * 9.0
			_bend.spine_03[1] += tip * 3.0
		_:
			# Нога подгибается, корпус кренится.
			_bend["thigh" + part_name.right(2)][1] += Vector3.LEFT * 7.0
			_bend["calf" + part_name.right(2)][1] += Vector3.RIGHT * 14.0
			_bend.spine_02[1] += Vector3.RIGHT * 4.0


func kick() -> void:
	_kick = 1.0


func muzzle() -> Vector3:
	return _tip.global_position


func _part_pose(part_name: String) -> Transform3D:
	var at: Array = _rests[part_name]
	return skeleton.get_bone_global_pose(at[0]) * (at[1] as Transform3D)


func _show_glow(color: Color, energy: float) -> void:
	for m: MeshInstance3D in [_mesh] + _gun_meshes:
		m.set_instance_shader_parameter("glow_color", color)
		m.set_instance_shader_parameter("glow", energy)


# --- Мёртвый ---

func fall(struck: RigidBody3D, pos: Vector3, dir: Vector3, velocity: Vector3) -> void:
	_dead = true
	_tree.active = false
	_show_glow(color, 0.12)
	_mesh.set_instance_shader_parameter("flash", 0.0)
	# Суставы держат тело вместе, а сами части больше не цепляются друг за друга на стыках.
	for row: Array in CONES:
		_cone(row)
	for row: Array in HINGES:
		_hinge(row)
	var list: Array = parts.values()
	for i in list.size():
		for j in i:
			if _touching(list[i], list[j]):
				list[i].add_collision_exception_with(list[j])
	for p: RigidBody3D in list:
		p.collision_layer = DEBRIS_LAYER
		p.collision_mask = 1 | DEBRIS_LAYER
		p.freeze = false
		p.linear_velocity = velocity + dir * 1.3
		p.angular_velocity = Vector3.ZERO
	struck.apply_impulse(dir * 42.0 + Vector3.UP * 6.0, pos - struck.global_position)
	_drop_gun(velocity + dir)
	# Упал: гасим остатки дрожи, чтобы тело улеглось.
	get_tree().create_timer(2.0, true, true).timeout.connect(_settle)


func _settle() -> void:
	for p: RigidBody3D in parts.values():
		if is_instance_valid(p):
			p.linear_damp = 3.0
			p.angular_damp = 6.0


func _touching(a: RigidBody3D, b: RigidBody3D) -> bool:
	var ra: float = a.get_meta("reach")
	var rb: float = b.get_meta("reach")
	return a.global_position.distance_to(b.global_position) < (ra + rb) * 0.95


func _process(_delta: float) -> void:
	if not _dead:
		return
	# Скелет повторяет физические части. Порядок в PARTS: сначала родители.
	var inv := skeleton.get_global_transform_interpolated().affine_inverse()
	for part_name: String in parts:
		var at: Array = _rests[part_name]
		var body: RigidBody3D = parts[part_name]
		skeleton.set_bone_global_pose(at[0], inv * body.get_global_transform_interpolated() * (at[1] as Transform3D).affine_inverse())


## 0: цел, 1: растаял.
func fade(amount: float) -> void:
	for m: MeshInstance3D in [_mesh] + _gun_meshes:
		m.set_instance_shader_parameter("dissolve", amount)


func _exit_tree() -> void:
	for j in _joints:
		PhysicsServer3D.free_rid(j)
	_joints.clear()


func _rest_frame(part_name: String, joint: Transform3D) -> Transform3D:
	var at: Array = _rests[part_name]
	return (skeleton.get_bone_global_rest(at[0]) * (at[1] as Transform3D)).affine_inverse() * joint


## Базис с осью X вдоль x и по возможности близкий к hint по Z.
static func _along(x: Vector3, hint: Vector3) -> Basis:
	x = x.normalized()
	var y := hint.cross(x).normalized()
	return Basis(x, y, x.cross(y))


func _cone(row: Array) -> void:
	var bone: int = _rests[row[0]][0]
	var at := skeleton.get_bone_global_rest(bone).origin
	var rest_dir: Vector3 = (skeleton.get_bone_global_rest(bone) * (_rests[row[0]][1] as Transform3D)).origin - at
	var mid: Vector3 = row[2] if row[2] != Vector3.ZERO else rest_dir
	var own := _along(rest_dir, Vector3.BACK if absf(rest_dir.normalized().z) < 0.8 else Vector3.UP)
	# Среднее направление получаем кратчайшим поворотом: скручивание остаётся нулевым.
	var center := Basis(_arc(rest_dir, mid, 1.0, PI)) * own
	var j := PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_cone_twist(j,
		parts[row[1]].get_rid(), _rest_frame(row[1], Transform3D(center, at)),
		parts[row[0]].get_rid(), _rest_frame(row[0], Transform3D(own, at)))
	PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, deg_to_rad(row[3]))
	PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, deg_to_rad(row[4]))
	PhysicsServer3D.joint_disable_collisions_between_bodies(j, true)
	_joints.append(j)


func _hinge(row: Array) -> void:
	var bone: int = _rests[row[0]][0]
	var at := skeleton.get_bone_global_rest(bone).origin
	var axis: Vector3 = row[2]
	var x := Vector3.UP if absf(axis.y) < 0.5 else Vector3.BACK
	var frame := Transform3D(Basis(x, axis.cross(x), axis), at)
	var j := PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_hinge(j,
		parts[row[1]].get_rid(), _rest_frame(row[1], frame), parts[row[0]].get_rid(), _rest_frame(row[0], frame))
	PhysicsServer3D.hinge_joint_set_flag(j, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
	PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER, deg_to_rad(-3.0))
	PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER, deg_to_rad(row[3]))
	PhysicsServer3D.joint_disable_collisions_between_bodies(j, true)
	_joints.append(j)


func _drop_gun(velocity: Vector3) -> void:
	_gun_body = RigidBody3D.new()
	_gun_body.collision_layer = DEBRIS_LAYER
	_gun_body.collision_mask = 1
	_gun_body.mass = 2.0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.05, 0.12, 0.3)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.01, -0.09)
	_gun_body.add_child(col)
	var at := gun.global_transform
	_owner.add_child(_gun_body)
	_gun_body.global_transform = at
	gun.reparent(_gun_body)
	_gun_body.linear_velocity = velocity + Vector3.UP * 1.2
	_gun_body.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	_gun_body.reset_physics_interpolation()


# --- Сборка ---

func _build_tree(player: AnimationPlayer) -> void:
	var bt := AnimationNodeBlendTree.new()
	for pair: Array in [["idle", "Idle_Loop"], ["ready", "Pistol_Idle_Loop"], ["walk", "Walk_Loop"], ["jog", "Jog_Fwd_Loop"]]:
		var a := AnimationNodeAnimation.new()
		a.animation = pair[1]
		bt.add_node(pair[0], a)
	for n: String in ["walk", "jog"]:
		bt.add_node(n + "_seek", AnimationNodeTimeSeek.new())
		bt.connect_node(n + "_seek", 0, n)
	for row: Array in [["gait", "walk_seek", "jog_seek"], ["stand", "idle", "ready"], ["legs", "stand", "gait"], ["upper", "legs", "ready"]]:
		var b := AnimationNodeBlend2.new()
		bt.add_node(row[0], b)
		bt.connect_node(row[0], 0, row[1])
		if row[0] != "upper":
			bt.connect_node(row[0], 1, row[2])
	# Отдельная копия стойки для верха тела: один узел дважды подключать нельзя.
	var hold := AnimationNodeAnimation.new()
	hold.animation = "Pistol_Idle_Loop"
	bt.add_node("hold", hold)
	bt.connect_node("upper", 1, "hold")
	var mask: AnimationNodeBlend2 = bt.get_node("upper")
	mask.filter_enabled = true
	for bone: String in _bones:
		if bone.begins_with("spine") or bone.begins_with("neck") or bone == "Head" or bone.begins_with("clavicle") \
				or "arm_" in bone or bone.begins_with("hand"):
			mask.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	bt.connect_node("output", 0, "upper")
	_tree = AnimationTree.new()
	_tree.tree_root = bt
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true


func _add_part(row: Array) -> void:
	var bone: int = _bones[row[1]]
	var from := skeleton.get_bone_global_rest(bone).origin
	var p := Part.new()
	p.name = row[0]
	p.owner_body = _owner
	p.damage_scale = row[4]
	p.mass = row[5]
	p.collision_layer = HIT_LAYER
	p.collision_mask = 0
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.angular_damp = 1.6
	p.linear_damp = 0.1
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	p.physics_material_override = pm
	var r: float = row[3]
	var center: Vector3
	var basis := Basis()
	var shape: Shape3D
	var reach := r
	if row[0] == "head":
		center = Vector3(0, 1.695, 0.022)
		shape = SphereShape3D.new()
		shape.radius = r * 1.15
	elif row[0] in ["pelvis", "belly", "chest"]:
		var box := BoxShape3D.new()
		match row[0]:
			"pelvis": box.size = Vector3(0.33, 0.2, 0.23)
			"belly": box.size = Vector3(0.29, 0.22, 0.21)
			"chest": box.size = Vector3(0.4, 0.27, 0.27)
		center = Vector3(0, {"pelvis": 0.95, "belly": 1.14, "chest": 1.36}[row[0]], from.z + 0.01)
		shape = box
	else:
		var to := skeleton.get_bone_global_rest(_bones[row[2]]).origin
		if row[0].begins_with("hand"):
			to += (to - from).normalized() * 0.13 # вместе с кистью
		elif row[0].begins_with("foot"):
			from.y = 0.05
			to.y = 0.05
			to += (to - from).normalized() * 0.05
		center = (from + to) * 0.5
		var cap := CapsuleShape3D.new()
		cap.radius = r
		cap.height = maxf(from.distance_to(to) + r * 0.6, r * 2.05)
		reach = cap.height * 0.5
		var y := (to - from).normalized()
		var x := y.cross(Vector3.BACK if absf(y.z) < 0.8 else Vector3.UP).normalized()
		basis = Basis(x, y, x.cross(y))
		shape = cap
	p.set_meta("reach", reach)
	var col := CollisionShape3D.new()
	col.shape = shape
	p.add_child(col)
	_rests[row[0]] = [bone, skeleton.get_bone_global_rest(bone).affine_inverse() * Transform3D(basis, center)]
	_owner.add_child(p)
	parts[row[0]] = p


## Энергетический пистолет. Дуло смотрит в -Z, ноль на рукояти.
func _build_gun() -> void:
	if _gun_parts.is_empty():
		var V := func(list: Array) -> Array:
			var out := []
			for i in range(0, list.size(), 2):
				out.append(Vector2(list[i], list[i + 1]))
			return out
		_gun_parts = [
			[Kit.extrude(V.call([-62, 22, 60, 18, 150, 26, 196, 34, 196, 66, 120, 88, -40, 86, -78, 60]), 46, 8), false],
			[Kit.extrude(V.call([-34, -78, 14, -78, 26, 30, -24, 30]), 32, 7), false],
			[Kit.extrude(V.call([60, -4, 140, 6, 150, 28, 60, 24]), 28, 5), false],
			[Kit.ribbon(V.call([22, -12, 44, -20, 62, -8, 64, 20]), 6, 12, 1.5), false],
			[Kit.extrude(V.call([196, 40, 212, 42, 212, 58, 196, 60]), 26, 4), true],
			[Kit.extrude(V.call([-20, 60, 130, 60, 122, 72, -20, 72]), 50, 2), true],
		]
	for pair: Array in _gun_parts:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.material_override = _gun_material(pair[1], kind if kind >= Kind.SPETSNAZ else Kind.GUNNER)
		gun.add_child(mi)
		_gun_meshes.append(mi)
	_tip.position = Vector3(0, 0.05, -0.215)
	gun.add_child(_tip)
	skeleton.add_child(gun)
	# Рукоять в ладони: в стойке с пистолетом ствол смотрит вперёд, верх вверх.
	var hand := Transform3D(Basis(Vector3(-0.998671, -0.041919, 0.029999), Vector3(0.02172, 0.185597, 0.982386), Vector3(-0.046748, 0.981731, -0.184439)), Vector3.ZERO)
	var palm := Vector3(0.025, 0.012, 0.045)
	_rests.gun = hand.affine_inverse() * Transform3D(Basis(Vector3.UP, PI), palm)


static var _gun_mats := {}


## look: чей контур по краю, у стрелка и Оптимуса он общий.
static func _gun_material(glowing: bool, look: int) -> ShaderMaterial:
	var key := Vector2i(int(glowing), look)
	if not _gun_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SKIN
		m.set_shader_parameter("part", 3 if glowing else 4)
		m.set_shader_parameter("look", look)
		_gun_mats[key] = m
	return _gun_mats[key]


class Part extends RigidBody3D:
	var owner_body: Node3D
	var damage_scale := 1.0

	func take_hit(damage: float, pos: Vector3, dir: Vector3, by: Node3D = null) -> String:
		return owner_body.hit_part(self, damage, pos, dir, by)
