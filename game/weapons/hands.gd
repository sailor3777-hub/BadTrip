extends Node3D
## Руки в перчатках для вида из глаз. Живут в координатах пистолета, поэтому двигаются вместе с ним.
## Поза пальцев: на каждый палец [сгиб 1, сгиб 2, сгиб 3, разворот вбок]. Подбирает их tools/fit_hands.gd.

const MODEL := preload("res://weapons/model/hands.scn")
const Beretta = preload("res://weapons/beretta_model.gd")
const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
const SIZE := 0.88 # кисть манекена крупнее человеческой, до спуска не подогнать
const FOREARM := 0.2726 * SIZE

var skeleton: Skeleton3D
var mesh: MeshInstance3D
var _bones := {}
var _rests := {}
var _signs := {}


func _init() -> void:
	var scene := MODEL.instantiate()
	add_child(scene)
	skeleton = scene.get_node("Skeleton3D")
	mesh = skeleton.get_node("Mesh")
	mesh.layers = Beretta.VIEW_LAYER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://weapons/glove.gdshader")
		m.set_shader_parameter("fov_override", Beretta.VIEW_FOV)
		m.set_shader_parameter("part", i)
		mesh.set_surface_override_material(i, m)
	mesh.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		_bones[n] = i
		_rests[n] = skeleton.get_bone_rest(i)
		# Плюс всегда сгибает к ладони: у левой кисти оси костей могут быть зеркальными.
		_signs[n] = 1.0 if skeleton.get_bone_global_rest(i).basis.z.y < 0.0 else -1.0


## Ставит кисть s ("r"/"l"), предплечье тянется к локтю elbow.
func place(s: String, hand: Transform3D, elbow: Vector3) -> void:
	skeleton.set_bone_pose(_bones["hand_" + s], hand.scaled_local(Vector3.ONE * SIZE))
	var y := (hand.origin - elbow).normalized()
	var x := (hand.basis.x - y * hand.basis.x.dot(y)).normalized()
	skeleton.set_bone_pose(_bones["lowerarm_" + s], Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * SIZE), hand.origin - y * FOREARM))


func bend(s: String, finger: String, curl: Array) -> void:
	for k in 3:
		var n := "%s_0%d_%s" % [finger, k + 1, s]
		var q: Quaternion = _rests[n].basis.get_rotation_quaternion()
		if k == 0:
			q = q * Quaternion(Vector3.BACK, curl[3] * (1.0 if s == "r" else -1.0))
		skeleton.set_bone_pose_rotation(_bones[n], q * Quaternion(Vector3.RIGHT, curl[k] * _signs[n]))


func pose(s: String, curls: Dictionary) -> void:
	for f: String in curls:
		bend(s, f, curls[f])


## Точки сустава, середин и кончика пальца в координатах пистолета.
func joints(s: String, finger: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in 3:
		out.append(skeleton.get_bone_global_pose(_bones["%s_0%d_%s" % [finger, k + 1, s]]).origin)
	out.append(skeleton.get_bone_global_pose(_bones["%s_03_%s" % [finger, s]]) * Vector3(0, 0.03, 0))
	return out
