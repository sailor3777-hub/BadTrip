extends Node3D
## Грузовой отсек корабля. Размеры в метрах, старт в южном конце (+Z).
## Геометрия из простых коробок, вид даёт cargo.gdshader с текстурами из world/textures.

const CARGO := preload("res://world/cargo.gdshader")
const TEXTURES := "res://world/textures/"

const Ambience = preload("res://world/ambience.gd")
const Medkit = preload("res://world/medkit.gd")

## Размер одного повтора текстуры, м.
const TILES := {
	hull = Vector2(8, 14), ceiling = Vector2(8, 8), deck = Vector2(4, 4), pillar = Vector2(1.5, 7), container = Vector2(5, 3.5),
	door = Vector2(4, 3.5), trench = Vector2(3, 3), grate = Vector2(2, 2), crate = Vector2(2, 1.2),
}
const COLD := Color(0.93, 0.96, 1.0)
const WARM := Color(1.0, 0.62, 0.30)
const ALARM := Color(1.0, 0.16, 0.06)
const WORLD_LAYER := 1 << 8 # по этому слою ложатся надписи: на врагов и руки не попадают

static var bare := false # серверу картинка не нужна
static var _textures := {}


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
	if not bare:
		_build_light()
		_build_signs()
		add_child(Ambience.new())


func _build_shell() -> void:
	var floor_mat := _material("trench", "deck", {deck_lines = true, light_color = ALARM, light_power = 5.0, pulse = 0.35})
	var wall_mat := _material("hull", "ceiling", {side_fit = false, ceiling = true, light_color = COLD, light_power = 3.5})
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
	var mat := _material("trench", "grate", {light_color = ALARM, light_power = 2.5, pulse = 0.35})
	var ramp := _material("trench", "deck", {edge_paint = 0.12, light_color = ALARM, light_power = 5.0, pulse = 0.35})
	_box(Vector3(-6, -4, -13), Vector3(15, -3, -4), mat)
	_wedge(Vector3(6, -3, -10), Vector3(15, 0, -7), Vector3.RIGHT, ramp)


func _build_platforms() -> void:
	var orange := _container("container", Color(0.95, 0.36, 0.10))
	var steps := _material("deck", "deck", {edge_paint = 0.07, edge_wear = 0.6})
	var teal := _container("container", Color(0.12, 0.52, 0.55))
	var ramp := _material("deck", "deck", {edge_paint = 0.14, edge_wear = 0.6})
	# Слева лестница.
	_box(Vector3(-24, 0, -30), Vector3(-14, 3, -16), orange)
	for i in 9:
		var top := 0.3 * (i + 1)
		var z := -11.5 - 0.5 * i
		_box(Vector3(-22, 0, -16), Vector3(-16, top, z), steps)
	# Справа длинная рампа, около 20°.
	_box(Vector3(14, 0, -30), Vector3(24, 4, -18), teal)
	_wedge(Vector3(16, 0, -18), Vector3(22, 4, -7), Vector3.FORWARD, ramp)
	# Столбы между платформами.
	var colors: Array[Color] = [Color(0.85, 0.66, 0.14), Color(0.62, 0.12, 0.09), Color(0.20, 0.36, 0.62)]
	for i in 3:
		var x := 8.0 * (i - 1)
		_box(Vector3(x - 2, 0, -26), Vector3(x + 2, 3.5, -22), _container("door", colors[i]))


func _build_jump_blocks() -> void:
	var mat := _crate(Color(0.42, 0.50, 0.32))
	var steel := _material("deck", "deck", {edge_paint = 0.14, edge_wear = 0.6})
	var pillar := _material("pillar", "deck", {light_color = WARM, light_power = 5.0, edge_wear = 0.7})
	# Лесенка из блоков: каждый на 1.2 м выше.
	for i in 4:
		var z := 20.0 - 5.0 * i
		_box(Vector3(-22, 0, z - 3), Vector3(-18, 1.2 * (i + 1), z), mat)
	# Крутая рампа, 35°, с площадкой.
	_wedge(Vector3(17, 0, 10), Vector3(22, 3, 14.3), Vector3.FORWARD, steel)
	_box(Vector3(17, 0, 5), Vector3(22, 3, 10), _container("container", Color(0.55, 0.57, 0.58)))
	# Колонны для стрейфа вокруг.
	for z: float in [4.0, 12.0]:
		for x: float in [-7.0, 7.0]:
			_box(Vector3(x - 0.75, 0, z - 0.75), Vector3(x + 0.75, 14, z + 0.75), pillar)


## Светлые ящики: всё, что проходится приседом, crouch jump или наклоном.
func _build_crouch_course() -> void:
	var mat := _crate(Color(0.95, 0.80, 0.55))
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
	env.background_color = Color(0.01, 0.012, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.70, 0.76)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.03
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.007
	env.volumetric_fog_albedo = Color(0.85, 0.86, 0.88)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Под горящими светильниками потолка (их рисует cargo.gdshader).
	for z: float in [-20.0, -4.0, 12.0, 28.0]:
		for x: float in [-12.0, 12.0]:
			_spot(Vector3(x, 13.7, z), COLD, 22.0)
	# Отражённый свет: тёплый у контейнеров, холодный у старта. Без теней.
	_fill(Vector3(0, 8, 20), COLD, 1.6, 22.0)
	_fill(Vector3(0, 7, -24), WARM, 3.2, 20.0)
	_fill(Vector3(-21, 4, 2), WARM, 1.6, 11.0)
	_fill(Vector3(21, 4, 2), COLD, 1.6, 11.0)
	# Аварийный свет траншеи.
	_fill(Vector3(-3, -1.2, -8.5), ALARM, 2.2, 8.0)
	_fill(Vector3(4, -1.2, -8.5), ALARM, 2.2, 8.0)
	_fill(Vector3(11, 0.4, -8.5), ALARM, 1.5, 6.0)

	# Металлу нужно, что отражать: отсек снимается один раз при загрузке.
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 7, 0)
	probe.size = Vector3(50, 24, 66)
	probe.origin_offset = Vector3(0, -2, 0)
	probe.box_projection = true
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.max_distance = 80.0
	probe.cull_mask = WORLD_LAYER
	add_child(probe)


func _build_signs() -> void:
	_sign("bay", Vector3(0, 0, 21), Vector2(8, 4))
	_sign("arrow", Vector3(0, 0, 13), Vector2(1.8, 2.1))
	_sign("arrow", Vector3(0, 0, 3.5), Vector2(1.8, 2.1))
	_sign("ring", Vector3(0, 0, -17.5), Vector2(6, 6))
	_sign("ring", Vector3(19, 4, -24), Vector2(6, 6))
	_sign("oil", Vector3(-9.5, 0, 8), Vector2(3.4, 3.4))
	_sign("oil", Vector3(15, 0, 24), Vector2(4.5, 3.5), 1.1)
	_sign("oil", Vector3(-11, 0, -8), Vector2(3, 4), 2.3)
	_sign("oil", Vector3(10.5, 0, -15.5), Vector2(3.5, 3), 0.6)


## Краска на палубе. Верх надписи смотрит вглубь отсека (-Z).
func _sign(id: String, pos: Vector3, size: Vector2, turn := 0.0) -> void:
	var d := Decal.new()
	d.texture_albedo = _texture("decal_" + id)
	d.size = Vector3(size.x, 0.4, size.y)
	d.position = pos
	d.rotation.y = turn
	d.cull_mask = WORLD_LAYER
	d.normal_fade = 0.6
	add_child(d)


func _spot(pos: Vector3, color: Color, energy: float) -> void:
	var light := SpotLight3D.new()
	light.position = pos
	light.rotation.x = -PI / 2
	light.spot_angle = 68.0
	light.spot_angle_attenuation = 0.8
	light.spot_range = 24.0
	light.spot_attenuation = 0.9
	light.light_color = color
	light.light_energy = energy
	light.light_size = 0.4
	light.shadow_enabled = true
	add_child(light)


func _fill(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.light_specular = 0.2
	light.omni_range = reach
	add_child(light)


func _container(side: String, color: Color) -> ShaderMaterial:
	return _material(side, "deck", {tint = color * 1.3, top_tint = color.lerp(Color.WHITE, 0.35), edge_paint = 0.14, edge_wear = 1.0})


func _crate(color: Color) -> ShaderMaterial:
	return _material("crate", "deck", {tint = color * 1.3, top_tint = color.lerp(Color.WHITE, 0.3), edge_paint = 0.1, edge_wear = 0.9})


func _material(side: String, top: String, more := {}) -> ShaderMaterial:
	if bare:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = CARGO
	mat.set_shader_parameter("side_col", _texture(side + "_col"))
	mat.set_shader_parameter("side_dat", _texture(side + "_dat"))
	mat.set_shader_parameter("side_tile", TILES[side])
	mat.set_shader_parameter("top_col", _texture(top + "_col"))
	mat.set_shader_parameter("top_dat", _texture(top + "_dat"))
	mat.set_shader_parameter("top_tile", TILES[top])
	# Из чего верх, по которому ходят: от этого зависит звук шага.
	mat.set_meta("surface", "grate" if top == "grate" else {container = "container", door = "container", crate = "crate"}.get(side, "deck"))
	mat.set_shader_parameter("detail", _texture("detail"))
	for key: String in more:
		mat.set_shader_parameter(key, more[key])
	return mat


## Держим загруженное между меню и матчем.
static func _texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = ImageTexture.create_from_image(load(TEXTURES + id + ".res"))
	return _textures[id]


func _box(a: Vector3, b: Vector3, mat: Material) -> void:
	var size := (b - a).abs()
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(mesh, shape, (a + b) * 0.5, mat, size)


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
	_solid(st.commit(), shape, center, mat, half * 2.0)


func _solid(mesh: Mesh, shape: Shape3D, pos: Vector3, mat: Material, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	if mat:
		body.set_meta("surface", mat.get_meta("surface"))
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = mat
	view.layers = 1 | WORLD_LAYER
	view.set_instance_shader_parameter("box_min", pos - size * 0.5)
	view.set_instance_shader_parameter("box_size", size)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(view)
	body.add_child(col)
	add_child(body)
