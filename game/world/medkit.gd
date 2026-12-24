extends Node3D
## Аптечка. Появляется снова через некоторое время.

const HEAL := 35.0
const RETURN_TIME := 15.0

var _away := 0.0
var _spin := Node3D.new()
var _light := OmniLight3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var case := StandardMaterial3D.new()
	case.albedo_color = Color(0.75, 0.78, 0.8)
	case.roughness = 0.4
	var cross := StandardMaterial3D.new()
	cross.albedo_color = Color(0.01, 0.05, 0.02)
	cross.emission_enabled = true
	cross.emission = Color(0.15, 1.0, 0.35)
	cross.emission_energy_multiplier = 2.5
	_spin.position.y = 0.55
	add_child(_spin)
	_box(Vector3(0.42, 0.32, 0.18), case)
	_box(Vector3(0.22, 0.07, 0.2), cross)
	_box(Vector3(0.07, 0.22, 0.2), cross)
	_light.light_color = Color(0.2, 1.0, 0.4)
	_light.light_energy = 1.2
	_light.omni_range = 3.0
	_light.position.y = 0.6
	add_child(_light)


func _process(delta: float) -> void:
	_spin.rotation.y += delta * 1.8
	_spin.position.y = 0.55 + sin(_spin.rotation.y * 1.5) * 0.06


func _physics_process(delta: float) -> void:
	if _away > 0.0:
		_away -= delta
		_show(_away <= 0.0)
		return
	var player: CharacterBody3D = get_tree().get_first_node_in_group("player")
	if player and global_position.distance_to(player.global_position) < 1.1 and player.heal(HEAL):
		_away = RETURN_TIME
		_show(false)


func _show(on: bool) -> void:
	_spin.visible = on
	_light.visible = on


func _box(size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	_spin.add_child(mi)
