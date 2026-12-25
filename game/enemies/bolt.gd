extends Node3D
## Летящий заряд врага. Достаточно медленный, чтобы увернуться.

const Sound = preload("res://core/sound.gd")
const Fx = preload("res://weapons/bullet_fx.gd")
const SPEED := 22.0
const LIFE := 4.0
const HEAD_RADIUS := 0.2
const BOT_DAMAGE := 30.0 # врагу от врага, куда бы ни попал

var player: CharacterBody3D
var shooter: Node3D
var ffa := false # в deathmatch заряд ранит и других врагов
var ghost := false # у сетевого игрока заряд только виден, урон считает сервер
var fx: Node3D # искры; на сервере их нет
var damage := 10.0
var velocity := Vector3.ZERO

var _age := 0.0
var _own: Array[RID] = []
static var _mesh: SphereMesh
static var _mat: StandardMaterial3D


func _ready() -> void:
	if _mesh == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.albedo_color = Color(6.0, 1.5, 0.5)
		_mesh = SphereMesh.new()
		_mesh.radius = 0.075
		_mesh.height = 0.15
		_mesh.radial_segments = 12
		_mesh.rings = 6
		_mesh.material = _mat
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.scale = Vector3(1, 1, 3.2)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.35, 0.12)
	light.light_energy = 1.6
	light.omni_range = 4.0
	add_child(light)


func launch(from: Vector3, dir: Vector3) -> void:
	if player:
		fx = player.weapon.fx
		var hiss := AudioStreamPlayer3D.new()
		hiss.stream = Fx.bank().flight[0]
		hiss.unit_size = 2.5
		hiss.max_distance = 18.0
		hiss.volume_db = -3.0
		hiss.max_db = -1.0
		hiss.attenuation_filter_db = -5.0
		hiss.bus = Sound.SPACE
		hiss.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		hiss.autoplay = true
		add_child(hiss)
	if ffa and is_instance_valid(shooter):
		for part: RigidBody3D in shooter.parts.values():
			_own.append(part.get_rid())
	velocity = dir * SPEED
	var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	global_transform = Transform3D(Basis.looking_at(dir, up), from)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFE:
		queue_free()
		return
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 if ffa else 1)
	q.exclude = _own
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var stop: Vector3 = hit.position if hit else to
	# Голова при наклоне торчит из-за укрытия отдельно от тела, поэтому проверяется сама.
	if player and Geometry3D.segment_intersects_sphere(from, stop, player.head_point(), HEAD_RADIUS).size() > 0:
		_strike(player, stop)
	elif hit:
		_strike(hit.collider, stop, hit.normal)
	else:
		global_position = to


func _strike(target: Object, pos: Vector3, normal := Vector3.UP) -> void:
	var by := shooter if is_instance_valid(shooter) else null
	if ghost:
		if target != player and fx:
			fx.burst(pos, normal if normal != Vector3.ZERO else Vector3.UP)
	elif player and target == player:
		player.take_damage(damage, pos - velocity, by)
	else:
		if fx:
			fx.burst(pos, normal if normal != Vector3.ZERO else Vector3.UP)
		if target.has_method("take_hit"):
			target.take_hit(BOT_DAMAGE / target.damage_scale, pos, velocity.normalized(), by)
	queue_free()
