extends Node3D
## Герметичные ворота в стене: две створки разъезжаются внутрь толщи стены.
## Открываются сами, когда рядом живой боец. По сети не передаются: каждая сторона считает по местам бойцов.
## Начало координат: середина проёма на уровне пола, проход вдоль Z.

const Sound = preload("res://core/sound.gd")
const Synth = preload("res://core/synth.gd")

const WIDTH := 3.0
const HEIGHT := 3.2
const THICK := 0.3
const SLIDE := WIDTH * 0.5 + 0.02 # с запасом: торец створки не мерцает в косяке
const REACH := 4.5 # м по горизонтали
const LEAD := 0.4 # сек: бегущему открываем заранее, по скорости
const BELOW := 1.2 # боец под мостиком ворота не открывает
const ABOVE := 2.6
const MOVE_TIME := 0.35
const HOLD := 1.0

const STRIPES := """
shader_type spatial;
varying vec3 p;
void vertex() {
	p = VERTEX;
}
void fragment() {
	float s = abs(fract((p.x + p.y) / 0.42) - 0.5);
	float f = fwidth(s);
	ALBEDO = mix(vec3(0.015), vec3(0.72, 0.4, 0.015), smoothstep(0.25 - f, 0.25 + f, s));
	ROUGHNESS = 0.55;
	METALLIC = 0.2;
}
"""

var bare := false # серверу картинка и звук не нужны
var open_amount := 0.0 # 0 закрыты, 1 открыты
var opening := false

var _wait := 0.0
var _leaves: Array[AnimatableBody3D] = []
var _lamp: StandardMaterial3D
var _voice: AudioStreamPlayer3D

static var _sound: AudioStreamWAV


func _ready() -> void:
	add_to_group("doors")
	for side: float in [-1.0, 1.0]:
		var leaf := AnimatableBody3D.new()
		leaf.collision_layer = 1
		leaf.collision_mask = 0
		leaf.position = Vector3(side * WIDTH * 0.25, HEIGHT * 0.5, 0)
		var shape := BoxShape3D.new()
		shape.size = Vector3(WIDTH * 0.5, HEIGHT, THICK)
		var col := CollisionShape3D.new()
		col.shape = shape
		leaf.add_child(col)
		add_child(leaf)
		_leaves.append(leaf)
	if not bare:
		_build_view()


func _physics_process(delta: float) -> void:
	if _someone_near():
		_wait = HOLD
	else:
		_wait = maxf(_wait - delta, 0.0)
	var want := _wait > 0.0
	if want != opening:
		opening = want
		_show_lamp()
		if _voice:
			Sound.play(_voice, 1.0 if want else 0.85)
	var k := move_toward(open_amount, 1.0 if opening else 0.0, delta / MOVE_TIME)
	if k == open_amount:
		return
	open_amount = k
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_leaves[i].position.x = side * (WIDTH * 0.25 + SLIDE * smoothstep(0.0, 1.0, k))


## Живой боец рядом или вот-вот будет, и примерно на высоте порога.
func _someone_near() -> bool:
	for f: CharacterBody3D in get_tree().get_nodes_in_group("fighters"):
		var at := f.global_position - global_position
		if f.dead or at.y < -BELOW or at.y > ABOVE:
			continue
		var from := Vector2(at.x, at.z)
		var to := from + Vector2(f.velocity.x, f.velocity.z) * LEAD
		if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, from, to).length() < REACH:
			return true
	return false


# --- Вид и звук ---

func _build_view() -> void:
	var steel := _paint(Color(0.36, 0.39, 0.42), 0.7, 0.42)
	var dark := _paint(Color(0.09, 0.10, 0.11), 0.6, 0.5)
	var shader := Shader.new()
	shader.code = STRIPES
	var stripes := ShaderMaterial.new()
	stripes.shader = shader
	for i in 2:
		var leaf := _leaves[i]
		var side := -1.0 if i == 0 else 1.0
		var w := WIDTH * 0.5
		_box(leaf, Vector3.ZERO, Vector3(w, HEIGHT, THICK), steel)
		# Накладки выступают из створки по обе стороны.
		_box(leaf, Vector3(0, -0.35, 0), Vector3(w - 0.01, 0.46, THICK + 0.04), stripes)
		for y: float in [-1.3, 0.55, 1.3]:
			_box(leaf, Vector3(0, y, 0), Vector3(w - 0.14, 0.14, THICK + 0.05), dark)
		_box(leaf, Vector3(-side * (w * 0.5 - 0.035), 0, 0), Vector3(0.06, HEIGHT - 0.02, THICK + 0.07), dark) # уплотнитель
	# Рама на обеих сторонах стены (стена 1 м) и индикаторы над проёмом.
	_lamp = StandardMaterial3D.new()
	_lamp.albedo_color = Color(0.02, 0.02, 0.02)
	_lamp.emission_enabled = true
	_lamp.emission_energy_multiplier = 3.0
	_show_lamp()
	for z: float in [-0.53, 0.53]:
		for side: float in [-1.0, 1.0]:
			_box(self, Vector3(side * (WIDTH * 0.5 + 0.14), HEIGHT * 0.5, z), Vector3(0.28, HEIGHT, 0.08), dark)
		_box(self, Vector3(0, HEIGHT + 0.21, z), Vector3(WIDTH + 0.56, 0.42, 0.08), dark)
		_box(self, Vector3(0, HEIGHT + 0.21, z + signf(z) * 0.045), Vector3(1.0, 0.14, 0.03), _lamp)
		for side: float in [-1.0, 1.0]:
			_box(self, Vector3(side * 1.1, HEIGHT + 0.21, z + signf(z) * 0.042), Vector3(0.7, 0.26, 0.02), stripes)
	if _sound == null:
		_sound = Synth.door()
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = _sound
	_voice.unit_size = 7.0
	_voice.max_distance = 45.0
	_voice.position.y = 0.2
	add_child(_voice)


func _show_lamp() -> void:
	if _lamp:
		_lamp.emission = Color(0.1, 1.0, 0.3) if opening else Color(1.0, 0.08, 0.04)


func _paint(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	return mat


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
