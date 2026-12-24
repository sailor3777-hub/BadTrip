extends Node3D
## Полигон для отладки движения. Размеры в метрах, старт в южном конце (+Z).

const GRID := preload("res://world/grid.gdshader")

const Medkit = preload("res://world/medkit.gd")

const CYAN := Color(0.08, 0.85, 0.8)
const MAGENTA := Color(0.95, 0.12, 0.6)
const ORANGE := Color(1.0, 0.42, 0.08)
const VIOLET := Color(0.42, 0.2, 1.0)


func _ready() -> void:
	_build_shell()
	_build_pit()
	_build_platforms()
	_build_jump_blocks()
	_build_crouch_course()
	_build_navigation()
	for pos: Vector3 in [Vector3(-13.5, 0, 12), Vector3(17, 0, 1), Vector3(-9, 0, -30), Vector3(21, 4, -28)]:
		var kit := Medkit.new()
		kit.position = pos
		add_child(kit)
	_build_light()


func _build_shell() -> void:
	var floor_mat := _material(Color(0.045, 0.05, 0.065), CYAN, 0.7)
	var wall_mat := _material(Color(0.05, 0.035, 0.07), VIOLET, 1.1)
	# Пол из кусков вокруг ямы и выезда из неё.
	_box(Vector3(-24, -3, -4), Vector3(24, 0, 32), floor_mat)
	_box(Vector3(-24, -3, -32), Vector3(24, 0, -13), floor_mat)
	_box(Vector3(-24, -3, -13), Vector3(-6, 0, -4), floor_mat)
	_box(Vector3(6, -3, -13), Vector3(24, 0, -10), floor_mat)
	_box(Vector3(6, -3, -7), Vector3(24, 0, -4), floor_mat)
	_box(Vector3(15, -3, -10), Vector3(24, 0, -7), floor_mat)
	# Стены и потолок.
	_box(Vector3(-25, -3, -33), Vector3(-24, 14, 33), wall_mat)
	_box(Vector3(24, -3, -33), Vector3(25, 14, 33), wall_mat)
	_box(Vector3(-24, -3, -33), Vector3(24, 14, -32), wall_mat)
	_box(Vector3(-24, -3, 32), Vector3(24, 14, 33), wall_mat)
	_box(Vector3(-25, 14, -33), Vector3(25, 15, 33), wall_mat)


## Яма 9 м: обычным бегом не перепрыгнуть, нужен разгон распрыжкой.
func _build_pit() -> void:
	var mat := _material(Color(0.08, 0.02, 0.03), MAGENTA, 2.0)
	_box(Vector3(-6, -4, -13), Vector3(15, -3, -4), mat)
	_wedge(Vector3(6, -3, -10), Vector3(15, 0, -7), Vector3.RIGHT, mat)


func _build_platforms() -> void:
	var mat := _material(Color(0.07, 0.045, 0.03), ORANGE, 1.6)
	# Слева лестница.
	_box(Vector3(-24, 0, -30), Vector3(-14, 3, -16), mat)
	for i in 9:
		var top := 0.3 * (i + 1)
		var z := -11.5 - 0.5 * i
		_box(Vector3(-22, 0, -16), Vector3(-16, top, z), mat)
	# Справа длинная рампа, около 20°.
	_box(Vector3(14, 0, -30), Vector3(24, 4, -18), mat)
	_wedge(Vector3(16, 0, -18), Vector3(22, 4, -7), Vector3.FORWARD, mat)
	# Столбы между платформами.
	for x: float in [-8.0, 0.0, 8.0]:
		_box(Vector3(x - 2, 0, -26), Vector3(x + 2, 3.5, -22), mat)


func _build_jump_blocks() -> void:
	var mat := _material(Color(0.03, 0.06, 0.06), CYAN, 1.8)
	# Лесенка из блоков: каждый на 1.2 м выше.
	for i in 4:
		var z := 20.0 - 5.0 * i
		_box(Vector3(-22, 0, z - 3), Vector3(-18, 1.2 * (i + 1), z), mat)
	# Крутая рампа, 35°, с площадкой.
	_wedge(Vector3(17, 0, 10), Vector3(22, 3, 14.3), Vector3.FORWARD, mat)
	_box(Vector3(17, 0, 5), Vector3(22, 3, 10), mat)
	# Колонны для стрейфа вокруг.
	for z: float in [4.0, 12.0]:
		for x: float in [-7.0, 7.0]:
			_box(Vector3(x - 0.75, 0, z - 0.75), Vector3(x + 0.75, 14, z + 0.75), mat)


## Розовое: всё, что проходится приседом, crouch jump или наклоном.
func _build_crouch_course() -> void:
	var mat := _material(Color(0.07, 0.03, 0.055), MAGENTA, 1.8)
	# Блок 1.8 м: обычный прыжок не достаёт, crouch jump достаёт.
	_box(Vector3(9.5, 0, 17), Vector3(13.5, 1.8, 21), mat)
	# Лаз высотой 1.3 м.
	_box(Vector3(-16, 0, 14), Vector3(-15, 2.3, 21), mat)
	_box(Vector3(-12, 0, 14), Vector3(-11, 2.3, 21), mat)
	_box(Vector3(-15, 1.3, 14), Vector3(-12, 2.3, 21), mat)
	# Укрытия, из-за которых удобно выглядывать.
	_box(Vector3(-2.5, 0, 7), Vector3(-1, 2.6, 7.6), mat)
	_box(Vector3(10, 0, 0), Vector3(13, 2.6, 0.6), mat)


## Карта проходимых мест для врагов, строится по готовой геометрии при загрузке.
func _build_navigation() -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"level"
	mesh.agent_radius = 0.5
	mesh.agent_height = 2.0
	mesh.agent_max_climb = 0.5
	mesh.agent_max_slope = 45.0
	mesh.filter_baking_aabb = AABB(Vector3(-25, -4, -33), Vector3(50, 14, 66))
	add_to_group(&"level")
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	add_child(region)
	region.bake_navigation_mesh(false)


func _build_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.7, 0.75, 0.9)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_lamp(Vector3(-12, 11, 20), Color(0.6, 0.95, 1.0), 9.0)
	_lamp(Vector3(12, 11, 20), Color(0.6, 0.95, 1.0), 9.0)
	_lamp(Vector3(-13, 11, -2), Color(0.8, 0.6, 1.0), 9.0)
	_lamp(Vector3(13, 11, -2), Color(0.8, 0.6, 1.0), 9.0)
	_lamp(Vector3(-15, 11, -23), Color(1.0, 0.7, 0.45), 9.0)
	_lamp(Vector3(15, 11, -23), Color(1.0, 0.7, 0.45), 9.0)
	_lamp(Vector3(0, -0.8, -8.5), MAGENTA, 6.0, 11.0)


func _lamp(pos: Vector3, color: Color, energy: float, reach := 28.0) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = true
	add_child(light)


func _material(base: Color, line: Color, glow: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GRID
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("line_color", line)
	mat.set_shader_parameter("glow", glow)
	return mat


func _box(a: Vector3, b: Vector3, mat: Material) -> void:
	var size := (b - a).abs()
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(mesh, shape, (a + b) * 0.5, mat)


## Клин, который поднимается в сторону dir (вдоль X или Z).
func _wedge(a: Vector3, b: Vector3, dir: Vector3, mat: Material) -> void:
	var center := (a + b) * 0.5
	var half := (b - a).abs() * 0.5
	var side := dir.cross(Vector3.UP)
	var run := dir * absf(half.dot(dir.abs()))
	var wide := side * absf(half.dot(side.abs()))
	var up := Vector3.UP * half.y
	# L/R: стороны; low: начало подъёма, base: низ задней стенки, top: верх.
	var low_l := -run - wide - up
	var low_r := -run + wide - up
	var base_l := run - wide - up
	var base_r := run + wide - up
	var top_l := run - wide + up
	var top_r := run + wide + up
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in [
		[low_l, top_l, top_r], [low_l, top_r, low_r],
		[base_l, base_r, top_r], [base_l, top_r, top_l],
		[low_l, base_l, top_l], [low_r, top_r, base_r],
		[low_l, low_r, base_r], [low_l, base_r, base_l],
	]:
		var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
		var outward: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0 - (low_l + low_r + base_l + base_r + top_l + top_r) / 6.0
		var order := [0, 1, 2]
		if n.dot(outward) < 0.0:
			n = -n
			order = [0, 2, 1]
		for i: int in order:
			st.set_normal(n)
			st.add_vertex(tri[i])
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([low_l, low_r, base_l, base_r, top_l, top_r])
	_solid(st.commit(), shape, center, mat)


func _solid(mesh: Mesh, shape: Shape3D, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = mat
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(view)
	body.add_child(col)
	add_child(body)
