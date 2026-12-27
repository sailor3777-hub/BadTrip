extends Node3D
## Причальные грузовые ворота, пока всегда закрыты и сплошные.
## Начало координат: середина проёма на уровне пола, на грани стены. +Z внутрь ангара, ширина вдоль X.
## Чтобы оживить: створки лежат отдельными телами в leaves (левая, правая), им хватит места разъехаться по X.

const Door = preload("res://world/door.gd")
const Carbon = preload("res://ui/carbon.gd")

const WIDTH := 10.0
const HEIGHT := 7.0
const THICK := 0.3 # створка
const JAMB := 0.9
const DEPTH := 0.6 # рама

var number := 1
var bare := false
var layers := 1 # на каком слое вид, чтобы чужой свет не лёг
var leaves: Array[StaticBody3D] = []

var _mats := {}


func _ready() -> void:
	if not bare:
		_make_materials()
	for side: float in [-1.0, 1.0]:
		var leaf := _body(Vector3(side * WIDTH * 0.25, HEIGHT * 0.5, THICK * 0.5))
		_solid(leaf, Vector3.ZERO, Vector3(WIDTH * 0.5, HEIGHT, THICK), "steel")
		leaves.append(leaf)
	var frame := _body(Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		_solid(frame, Vector3(side * (WIDTH + JAMB) * 0.5, HEIGHT * 0.5, DEPTH * 0.5), Vector3(JAMB, HEIGHT, DEPTH), "frame")
	_solid(frame, Vector3(0, HEIGHT + 0.6, DEPTH * 0.5), Vector3(WIDTH + JAMB * 2.0, 1.2, DEPTH), "frame")
	if not bare:
		_build_view(frame)


func _build_view(frame: Node3D) -> void:
	for i in 2:
		var leaf := leaves[i]
		var side := -1.0 if i == 0 else 1.0
		var w := WIDTH * 0.5
		var face := THICK * 0.5
		for y: float in [-3.25, -0.9, 0.45, 1.8, 3.2]:
			_box(leaf, Vector3(0, y, face + 0.04), Vector3(w - 0.3, 0.22, 0.08), "dark")
		for x: float in [-2.2, 2.2]:
			_box(leaf, Vector3(x, 0, face + 0.02), Vector3(0.18, HEIGHT - 0.1, 0.04), "frame")
		_box(leaf, Vector3(0, -2.2, face + 0.05), Vector3(w - 0.02, 0.9, 0.1), "stripes")
		_box(leaf, Vector3(-side * (w * 0.5 - 0.08), 0, face + 0.07), Vector3(0.14, HEIGHT - 0.04, 0.14), "dark") # уплотнитель
	_label(leaves[0], str(number), Vector3(0, -0.2 + 1.3, THICK * 0.5 + 0.1), 2.6)
	_label(leaves[1], "ПРИЧАЛ", Vector3(0, -0.2 + 1.3, THICK * 0.5 + 0.1), 0.8)
	_label(frame, str(number), Vector3(0, HEIGHT + 0.6, DEPTH + 0.07), 0.9)
	_box(frame, Vector3(0, HEIGHT + 0.6, DEPTH + 0.02), Vector3(1.6, 1.0, 0.04), "dark")
	# Стыковочный обод: уплотнение вокруг проёма и захваты.
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH * 0.5 + 0.12)
		_box(frame, Vector3(x, HEIGHT * 0.5, DEPTH + 0.06), Vector3(0.24, HEIGHT, 0.12), "dark")
		_box(frame, Vector3(side * (WIDTH * 0.5 + 0.55), HEIGHT * 0.5, DEPTH + 0.015), Vector3(0.45, HEIGHT - 0.1, 0.03), "stripes")
		for y: float in [1.0, 3.5, 6.0]:
			_box(frame, Vector3(side * (WIDTH * 0.5 + 0.2), y, DEPTH + 0.14), Vector3(0.6, 0.45, 0.28), "steel")
		for y: float in [2.25, 4.75]:
			_box(frame, Vector3(side * (WIDTH * 0.5 + 0.55), y, DEPTH + 0.08), Vector3(0.3, 0.55, 0.14), "lamp")
		_box(frame, Vector3(side * 4.6, HEIGHT + 0.6, DEPTH + 0.06), Vector3(1.2, 0.3, 0.12), "lamp")
		_box(frame, Vector3(side * 2.4, HEIGHT + 0.6, DEPTH + 0.02), Vector3(2.4, 0.6, 0.04), "stripes")
	_box(frame, Vector3(0, HEIGHT + 0.12, DEPTH + 0.06), Vector3(WIDTH + 0.48, 0.24, 0.12), "dark")
	for x: float in [-3.4, 3.4]:
		_box(frame, Vector3(x, HEIGHT + 0.05, DEPTH + 0.16), Vector3(0.7, 0.4, 0.28), "steel")
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.12, 0.06)
	light.light_energy = 1.1
	light.light_specular = 0.3
	light.omni_range = 6.0
	light.light_cull_mask = 0xFFFFF
	light.position = Vector3(0, HEIGHT - 0.6, 1.6)
	add_child(light)


func _make_materials() -> void:
	for row: Array in [["steel", Color(0.36, 0.39, 0.42), 0.7, 0.45], ["frame", Color(0.16, 0.18, 0.2), 0.7, 0.45], ["dark", Color(0.06, 0.07, 0.08), 0.5, 0.55]]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = row[1]
		mat.metallic = row[2]
		mat.roughness = row[3]
		_mats[row[0]] = mat
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.02, 0.02, 0.02)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.08, 0.04)
	lamp.emission_energy_multiplier = 3.0
	_mats.lamp = lamp
	var shader := Shader.new()
	shader.code = Door.STRIPES
	var stripes := ShaderMaterial.new()
	stripes.shader = shader
	_mats.stripes = stripes


func _body(pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	return body


## Коробка с телом: держит людей, пули и взгляд.
func _solid(body: StaticBody3D, pos: Vector3, size: Vector3, mat: String) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)
	if not bare:
		_box(body, pos, size, mat)


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mats[mat]
	mi.position = pos
	mi.layers = layers
	parent.add_child(mi)


## tall: высота букв, м.
func _label(parent: Node3D, text: String, pos: Vector3, tall: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Carbon.label_font()
	l.font_size = 200
	l.pixel_size = tall / 200.0
	l.outline_size = 0
	l.modulate = Color(0.85, 0.82, 0.72)
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.layers = layers
	parent.add_child(l)
