extends Node3D
## Следы пуль, искры, трассеры и гильзы. Всё из запасов по кругу: память не растёт.

const Sound = preload("res://core/sound.gd")
const Synth = preload("res://core/synth.gd")
const HOLE_SHADER := preload("res://weapons/bullet_hole.gdshader")
const MAX_HOLES := 80
const MAX_SPARKS := 8
const MAX_SHELLS := 24
const TRACER_SPEED := 220.0
const MAX_KNOCKS := 10
const EAR := 3.0 # м: ближе этого пуля слышна в полёте
const RICOCHET := 0.16 # доля попаданий в железо, после которых пуля визжит

var hole_count := 0
var last_hit := Vector3.ZERO
var last_knock := "" # чем прозвучало последнее попадание
var whizzes := 0

var _holes: Array[MeshInstance3D] = []
var _sparks: Array[GPUParticles3D] = []
var _shells: Array[RigidBody3D] = []
var _spark_i := 0
var _shell_i := 0
var _hole_mat: ShaderMaterial
var _tracer_mat: StandardMaterial3D
var _tink: AudioStreamWAV
var _knocks: Array[AudioStreamPlayer3D] = []
var _knock_i := 0

static var _bank := {}


func _init() -> void:
	_hole_mat = ShaderMaterial.new()
	_hole_mat.shader = HOLE_SHADER
	_tracer_mat = _glow(Color(1.0, 0.72, 0.3), 5.0)
	_tink = Synth.clicks([0.0], 4300.0, 34.0, 0.35)
	for i in MAX_SPARKS:
		_sparks.append(_make_sparks())
		add_child(_sparks[i])
	for i in MAX_KNOCKS:
		var a := AudioStreamPlayer3D.new()
		a.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_knocks.append(a)
		add_child(a)


static func bank() -> Dictionary:
	if _bank.is_empty():
		_bank = Synth.impacts()
	return _bank


func impact(pos: Vector3, normal: Vector3) -> void:
	var hit := _struck(pos, normal)
	if not hit is AnimatableBody3D: # на створке ворот дырка повисла бы в воздухе
		_add_hole(pos, normal)
	sparks(pos, normal)
	var surface: String = hit.get_meta("surface", "deck") if hit else "deck"
	_knock(surface, pos + normal * 0.1, -7.0 if surface in ["grate", "container"] else -3.0)
	if surface != "crate" and randf() < RICOCHET:
		_knock("ricochet", pos + normal * 0.6, -9.0)


## Пуля попала в бойца.
func body_hit(pos: Vector3, normal: Vector3) -> void:
	sparks(pos, normal)
	_knock("body", pos + normal * 0.1, -3.0)


## Заряд бота разбился.
func burst(pos: Vector3, normal: Vector3) -> void:
	sparks(pos, normal)
	_knock("plasma", pos + normal * 0.1, -6.0)


## Чужая пуля прошла от from до to: если рядом с ухом, слышен свист.
func pass_by(from: Vector3, to: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ear := cam.global_position
	var near := Geometry3D.get_closest_point_to_segment(ear, from, to)
	var gap := near.distance_to(ear)
	# Конец отрезка: пуля не пролетела мимо, а вылетела или воткнулась.
	if gap > EAR or near.distance_to(from) < 1.0 or near.distance_to(to) < 0.5:
		return
	whizzes += 1
	_knock("whizz", near, lerpf(-7.0, -16.0, gap / EAR))


func _knock(kind: String, pos: Vector3, db: float) -> void:
	last_knock = kind
	var a := _knocks[_knock_i]
	_knock_i = (_knock_i + 1) % MAX_KNOCKS
	a.global_position = pos
	a.stream = bank()[kind].pick_random()
	a.unit_size = 6.0
	a.volume_db = db
	a.max_distance = 60.0
	a.max_db = -8.0 if kind == "whizz" else 3.0 # у самого уха свист не должен бить громче выстрела
	Sound.play(a, randf_range(0.92, 1.08))


func _struck(pos: Vector3, normal: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(pos + normal * 0.05, pos - normal * 0.05, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.collider if hit else null


func sparks(pos: Vector3, normal: Vector3) -> void:
	var up := Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP
	var s := _sparks[_spark_i]
	_spark_i = (_spark_i + 1) % MAX_SPARKS
	s.global_transform = Transform3D(Basis.looking_at(normal, up), pos + normal * 0.02)
	s.restart()


func _add_hole(pos: Vector3, normal: Vector3) -> void:
	var hole: MeshInstance3D
	if _holes.size() < MAX_HOLES:
		hole = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.11
		hole.mesh = quad
		hole.material_override = _hole_mat
		hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hole.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(hole)
		_holes.append(hole)
	else:
		hole = _holes[hole_count % MAX_HOLES]
	hole_count += 1
	last_hit = pos
	var up := Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP
	hole.global_transform = Transform3D(Basis.looking_at(-normal, up), pos + normal * 0.004)
	hole.set_instance_shader_parameter("seed", randf() * TAU)
	hole.set_instance_shader_parameter("heat", 1.0)
	create_tween().tween_method(
		func(h: float) -> void: hole.set_instance_shader_parameter("heat", h), 1.0, 0.0, 0.7)


func tracer(from: Vector3, to: Vector3) -> void:
	var dist := from.distance_to(to)
	if dist < 2.5:
		return
	var dir := (to - from) / dist
	var length := minf(2.2, dist * 0.4)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, length)
	mi.mesh = box
	mi.material_override = _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	mi.global_transform = Transform3D(Basis.looking_at(dir, up), from + dir * length)
	var tw := create_tween()
	tw.tween_property(mi, "global_position", to - dir * length * 0.5, dist / TRACER_SPEED)
	tw.tween_callback(mi.queue_free)


func eject(xf: Transform3D, vel: Vector3, player: PhysicsBody3D, size := Vector3.ONE) -> void:
	var shell: RigidBody3D
	if _shells.size() < MAX_SHELLS:
		shell = _make_shell()
		add_child(shell)
		shell.add_collision_exception_with(player)
		_shells.append(shell)
	else:
		shell = _shells[_shell_i]
		_shell_i = (_shell_i + 1) % MAX_SHELLS
	shell.global_transform = xf
	shell.get_meta("mesh").scale = size
	shell.linear_velocity = vel
	shell.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-30, 30), randf_range(-20, 20))
	shell.sleeping = false
	shell.set_meta("rang", 0)
	shell.reset_physics_interpolation()


func _make_shell() -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.02
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.45
	pm.friction = 0.6
	body.physics_material_override = pm
	var shape := CylinderShape3D.new()
	shape.radius = 0.008
	shape.height = 0.028
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0065
	mesh.bottom_radius = 0.0068
	mesh.height = 0.026
	mesh.radial_segments = 12
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.95, 0.66, 0.25)
	brass.metallic = 0.7
	brass.roughness = 0.28
	brass.emission_enabled = true
	brass.emission = Color(0.25, 0.14, 0.03)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = brass
	body.add_child(mi)
	body.set_meta("mesh", mi)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = _tink
	snd.unit_size = 3.0
	snd.volume_db = -8.0
	body.add_child(snd)
	body.body_entered.connect(func(_b: Node) -> void:
		var rang: int = body.get_meta("rang", 0)
		if rang < 2:
			body.set_meta("rang", rang + 1)
			Sound.play(snd, randf_range(0.9, 1.15)))
	return body


func _make_sparks() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.4
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 1.0
	p.local_coords = false
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.visibility_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8)
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 0, -1)
	m.spread = 55.0
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 9.0
	m.gravity = Vector3(0, -18, 0)
	m.scale_min = 0.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	var tex := CurveTexture.new()
	tex.curve = curve
	m.scale_curve = tex
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.13)
	quad.material = _glow(Color(1.0, 0.6, 0.2), 6.0)
	p.draw_pass_1 = quad
	return p


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
