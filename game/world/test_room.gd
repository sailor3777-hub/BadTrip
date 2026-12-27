extends Node3D
## Грузовой отсек корабля. Размеры в метрах, старт в южном конце (+Z).
## Геометрия из простых коробок, вид даёт cargo.gdshader с текстурами из world/textures.

const CARGO := preload("res://world/cargo.gdshader")
const TEXTURES := "res://world/textures/"

const Ambience = preload("res://world/ambience.gd")
const Medkit = preload("res://world/medkit.gd")
const Door = preload("res://world/door.gd")
const DockGate = preload("res://world/dock_gate.gd")
const GLASS := preload("res://world/glass.gdshader")

## Размер одного повтора текстуры, м.
const TILES := {
	hull = Vector2(8, 14), ceiling = Vector2(8, 8), deck = Vector2(4, 4), pillar = Vector2(1.5, 7), container = Vector2(5, 3.5),
	door = Vector2(4, 3.5), trench = Vector2(3, 3), grate = Vector2(2, 2), crate = Vector2(2, 1.2),
}
const COLD := Color(0.93, 0.96, 1.0)
const WARM := Color(1.0, 0.62, 0.30)
const ALARM := Color(1.0, 0.16, 0.06)
const WORLD_LAYER := 1 << 8 # по этому слою ложатся надписи: на врагов и руки не попадают
# Свет без теней не должен пробивать плиту: коробки этажей на своих слоях.
const UPPER_LAYER := 1 << 9
const LOWER_LAYER := 1 << 10
const UPPER_MASK := 0xFFFFF & ~(LOWER_LAYER | WORLD_LAYER)
const LOWER_MASK := 0xFFFFF & ~(UPPER_LAYER | WORLD_LAYER)
## Нижний ангар: пол на -14 (период текстуры стен), рампа вниз на всю ширину проёма.
const LOWER_FLOOR := -14.0
const RAMP_FOOT := -18.0 # x, где рампа касается нижнего пола
const RAMP_TOP := 12.0
const DOCKS: Array[float] = [-24.5, -8.5, 7.5, 23.5] # середины причальных ворот по z

static var bare := false # серверу картинка не нужна
static var _textures := {}

var _layer := UPPER_LAYER # на этот слой ложатся новые коробки
var _wall_mat: ShaderMaterial


func _ready() -> void:
	_build_shell()
	_build_lower()
	_build_platforms()
	_build_jump_blocks()
	_build_crouch_course()
	_build_corridor()
	_build_navigation()
	for pos: Vector3 in [Vector3(-13.5, 0, 12), Vector3(17, 0, 1), Vector3(-9, 0, -30), Vector3(21, 4, -28)]:
		var kit := Medkit.new()
		kit.position = pos
		add_child(kit)
	# Ворота тоже после запекания: в навигацию створки не попадают.
	for pos: Vector3 in [Vector3(-19, 3, -32.5), Vector3(19, 4, -32.5)]:
		var door := Door.new()
		door.position = pos
		door.bare = bare
		add_child(door)
	if not bare:
		_build_light()
		_build_signs()
		add_child(Ambience.new())


func _build_shell() -> void:
	var floor_mat := _material("trench", "deck", {deck_lines = true, light_color = ALARM, light_power = 5.0, pulse = 0.35})
	var wall_mat := _material("hull", "ceiling", {side_fit = false, ceiling = true, light_color = COLD, light_power = 3.5})
	_wall_mat = wall_mat
	# Плита между этажами из кусков вокруг проёма вниз.
	_slab(Vector3(-24, -3, -4), Vector3(24, 0, 32), floor_mat)
	_slab(Vector3(-24, -3, -32), Vector3(24, 0, -13), floor_mat)
	_slab(Vector3(-24, -3, -13), Vector3(-6, 0, -4), floor_mat)
	_slab(Vector3(12, -3, -13), Vector3(24, 0, -4), floor_mat)
	# Стены и потолок.
	_box(Vector3(-25, -3, -33), Vector3(-24, 14, 33), wall_mat)
	_box(Vector3(24, -3, -33), Vector3(25, 14, 33), wall_mat)
	_build_north_wall(wall_mat)
	_box(Vector3(-24, -3, 32), Vector3(24, 14, 33), wall_mat)
	_box(Vector3(-25, 14, -33), Vector3(25, 15, 33), wall_mat)


## Северная стена из кусков: проёмы под ворота и окна в коридор.
func _build_north_wall(mat: Material) -> void:
	# Подоконники и пороги без потолочных ламп: куски у проёмов сверху гладкие.
	var sill := _material("hull", "deck", {side_fit = false, light_color = COLD, light_power = 3.5})
	# Проёмы: левый край, правый край, низ, верх.
	var x := -24.0
	for hole: Array in [[-20.5, -17.5, 3.0, 6.2], [-11.5, -4.5, 4.0, 6.6], [4.5, 11.5, 4.0, 6.6], [17.5, 20.5, 4.0, 7.2]]:
		_box(Vector3(x, -3, -33), Vector3(hole[0], 14, -32), mat)
		_box(Vector3(hole[0], -3, -33), Vector3(hole[1], hole[2], -32), sill)
		_box(Vector3(hole[0], hole[3], -33), Vector3(hole[1], 14, -32), sill)
		x = hole[1]
	_box(Vector3(x, -3, -33), Vector3(24, 14, -32), mat)


## Коридор второго этажа за северной стеной: пол на 3 м, ворота с платформ, окна в ангар.
func _build_corridor() -> void:
	var deck := _material("hull", "deck", {side_fit = false, light_color = COLD, light_power = 3.5})
	var hull := _material("hull", "ceiling", {side_fit = false, ceiling = true, light_color = COLD, light_power = 3.5})
	var steel := _material("deck", "deck", {edge_paint = 0.14, edge_wear = 0.6})
	_box(Vector3(-24, 2, -42), Vector3(24, 3, -33), deck)
	# Стены и крыша выше коробки навигации: иначе на крыше появится остров проходимости.
	_box(Vector3(-25, 2, -43), Vector3(25, 11, -42), hull)
	_box(Vector3(-25, 2, -42), Vector3(-24, 11, -33), hull)
	_box(Vector3(24, 2, -42), Vector3(25, 11, -33), hull)
	_box(Vector3(-24, 8, -42), Vector3(24, 11, -33), hull)
	# Мостики через проход у стены.
	_box(Vector3(-20.5, 2.7, -32), Vector3(-17.5, 3, -30), steel)
	_box(Vector3(17.5, 3.7, -32), Vector3(20.5, 4, -30), steel)
	# Площадка у правых ворот и пологий съезд с неё.
	_box(Vector3(17, 3, -36), Vector3(21, 4, -33), steel)
	_wedge(Vector3(13, 3, -36), Vector3(17, 4, -33), Vector3.RIGHT, steel)
	for x: float in [-8.0, 8.0]:
		_window(Vector3(x - 3.5, 4, -32.5), Vector3(x + 3.5, 6.6, -32.5))


## Окно из бронестекла: не пройти и не прострелить. a и b: углы проёма по середине стены.
func _window(a: Vector3, b: Vector3) -> void:
	var size := b - a + Vector3(0, 0, 0.1)
	var body := StaticBody3D.new()
	body.position = (a + b) * 0.5
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	if bare:
		return
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	_view(body, Vector3.ZERO, size, glass)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.30, 0.33, 0.36)
	steel.metallic = 0.8
	steel.roughness = 0.4
	for side: float in [-1.0, 1.0]:
		_view(body, Vector3(side * (size.x * 0.5 - 0.06), 0, 0), Vector3(0.12, size.y, 0.24), steel)
		_view(body, Vector3(0, side * (size.y * 0.5 - 0.06), 0), Vector3(size.x - 0.24, 0.12, 0.24), steel)
	_view(body, Vector3.ZERO, Vector3(0.1, size.y - 0.24, 0.2), steel)


## Только вид, без тела и тени.
func _view(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Нижний ангар и рампа на него. Проём 9 м вдоль z: обычным бегом не перепрыгнуть, нужен разгон распрыжкой.
func _build_lower() -> void:
	var ramp := _material("deck", "deck", {edge_paint = 0.14, edge_wear = 0.6})
	_layer = UPPER_LAYER | LOWER_LAYER # рампу видно с обоих этажей
	_wedge(Vector3(RAMP_FOOT, LOWER_FLOOR, -13), Vector3(RAMP_TOP, 0, -4), Vector3.RIGHT, ramp)
	_layer = LOWER_LAYER
	var deck := _material("hull", "deck", {side_fit = false, light_color = COLD, light_power = 3.5})
	var grate := _material("trench", "grate", {edge_paint = 0.14, light_color = COLD, light_power = 2.5})
	var low := LOWER_FLOOR - 1.0
	_box(Vector3(-21, low, -32), Vector3(24, LOWER_FLOOR, 32), deck)
	# У западной стены перед каждыми воротами решётка с жёлтой каймой.
	var z := -32.0
	for c: float in DOCKS:
		_box(Vector3(-24, low, z), Vector3(-21, LOWER_FLOOR, c - 5), deck)
		_box(Vector3(-24, low, c - 5), Vector3(-21, LOWER_FLOOR, c + 5), grate)
		z = c + 5
	_box(Vector3(-24, low, z), Vector3(-21, LOWER_FLOOR, 32), deck)
	_box(Vector3(-25, low, -33), Vector3(-24, -3, 33), _wall_mat)
	_box(Vector3(24, low, -33), Vector3(25, -3, 33), _wall_mat)
	_box(Vector3(-24, low, -33), Vector3(24, -3, -32), _wall_mat)
	_box(Vector3(-24, low, 32), Vector3(24, -3, 33), _wall_mat)
	for i in DOCKS.size():
		var gate := DockGate.new()
		gate.number = i + 1
		gate.bare = bare
		gate.layers = LOWER_LAYER | WORLD_LAYER
		gate.position = Vector3(-24, LOWER_FLOOR, DOCKS[i])
		gate.rotation.y = PI / 2
		add_child(gate)
	_layer = UPPER_LAYER


## Кусок плиты: тело одно, а снизу вместо палубы потолок с балками и лампами.
func _slab(a: Vector3, b: Vector3, mat: Material) -> void:
	var size := b - a
	var body := StaticBody3D.new()
	body.position = (a + b) * 0.5
	if mat:
		body.set_meta("surface", mat.get_meta("surface"))
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	const SKIN := 0.02
	for row: Array in [[a.y + SKIN, b.y, mat, UPPER_LAYER], [a.y, a.y + SKIN, _wall_mat, LOWER_LAYER]]:
		var part := Vector3(size.x, row[1] - row[0], size.z)
		var mesh := BoxMesh.new()
		mesh.size = part
		var at := Vector3(body.position.x, (row[0] + row[1]) * 0.5, body.position.z)
		_skin(body, mesh, at - body.position, at - part * 0.5, part, row[2], row[3])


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
	mesh.filter_baking_aabb = AABB(Vector3(-25, -15.5, -43.5), Vector3(50, 25.5, 76.5))
	add_to_group(&"level")
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	add_child(region)
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, self)
	# Клин внутри пустой: без этого на нижнем полу под рампой вырастет остров, куда не попасть.
	var slope := -LOWER_FLOOR / (RAMP_TOP - RAMP_FOOT)
	for x in range(int(RAMP_FOOT) + 4, int(RAMP_TOP), 2):
		_carve(source, x, -12.9, x + 2, -4.1, LOWER_FLOOR - 0.5, (x - RAMP_FOOT) * slope - 0.1)
	# У подножия бок клина чуть выше шага: по навигации там можно, ногами нельзя.
	# Вырезаем углы, чтобы боты заходили только с торца, не срезая сбоку.
	_carve(source, RAMP_FOOT - 1, -14.5, RAMP_FOOT + 4, -12.25, LOWER_FLOOR - 0.5, 2.6) # нижняя рампа
	_carve(source, RAMP_FOOT - 1, -4.75, RAMP_FOOT + 4, -2.5, LOWER_FLOOR - 0.5, 2.6)
	_carve(source, 9, -13.75, 11.25, -12.5, -2.5, 3.0) # и у верха нижней
	_carve(source, 9, -4.5, 11.25, -3.25, -2.5, 3.0)
	_carve(source, 14.5, -10.5, 16.75, -6, -0.5, 3.0) # длинная рампа: мимо неё выходят с нижней
	_carve(source, 12, -37.5, 16, -35.25, 2.5, 2.5) # съезд в коридоре
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	region.navigation_mesh = mesh


## Убрать прямоугольник из навигации: от высоты from на height вверх.
func _carve(source: NavigationMeshSourceGeometryData3D, x0: float, z0: float, x1: float, z1: float, from: float, height: float) -> void:
	source.add_projected_obstruction(PackedVector3Array([Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]), from, height, true)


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
	# Нижний ангар: холодный свет под лампами потолка. Без теней: там пусто, а игра идёт и на ноутбуке.
	for z: float in [-20.0, -4.0, 12.0, 28.0]:
		for x: float in [-12.0, 12.0]:
			# У верха рампы лампу отодвигаем от проёма: иначе она внутри клина.
			_spot(Vector3(x, -3.3, -2.0 if x > 0.0 and z == -4.0 else z), COLD, 14.0, LOWER_MASK, false)
	for z: float in [-18.0, 14.0]:
		_fill(Vector3(0, -7, z), COLD, 1.8, 26.0, LOWER_MASK)
	# Отражённый свет: тёплый у контейнеров, холодный у старта. Без теней.
	_fill(Vector3(0, 8, 20), COLD, 1.6, 22.0)
	_fill(Vector3(0, 7, -24), WARM, 3.2, 20.0)
	_fill(Vector3(-21, 4, 2), WARM, 1.6, 11.0)
	_fill(Vector3(21, 4, 2), COLD, 1.6, 11.0)
	# Коридор: холодный свет вдоль, тёплый у ворот. Без теней.
	for x: float in [-12.0, 0.0, 12.0]:
		_fill(Vector3(x, 7, -38), COLD, 2.6, 11.0)
	_fill(Vector3(-20, 6.5, -36), WARM, 2.0, 8.0)
	_fill(Vector3(20, 6.8, -37), WARM, 2.0, 8.0)
	# Аварийный свет проёма.
	_fill(Vector3(-3, -1.5, -8.5), ALARM, 2.2, 8.0)
	_fill(Vector3(3, -1.5, -8.5), ALARM, 2.2, 8.0)
	_fill(Vector3(9, -0.4, -8.5), ALARM, 1.5, 6.0)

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
	probe.reflection_mask = UPPER_MASK
	add_child(probe)
	# Коридору свои отражения.
	var hall := probe.duplicate() as ReflectionProbe
	hall.position = Vector3(0, 5.5, -37.5)
	hall.size = Vector3(48.2, 5.2, 9.2)
	hall.origin_offset = Vector3.ZERO
	add_child(hall)
	var below := hall.duplicate() as ReflectionProbe
	below.position = Vector3(0, -8.5, 0)
	below.size = Vector3(50, 11.2, 66)
	below.reflection_mask = LOWER_MASK
	add_child(below)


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


func _spot(pos: Vector3, color: Color, energy: float, mask := 0xFFFFF, shadow := true) -> void:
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
	light.shadow_enabled = shadow
	light.light_cull_mask = mask
	add_child(light)


func _fill(pos: Vector3, color: Color, energy: float, reach: float, mask := UPPER_MASK) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.light_specular = 0.2
	light.omni_range = reach
	light.light_cull_mask = mask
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
	var col := CollisionShape3D.new()
	col.shape = shape
	_skin(body, mesh, Vector3.ZERO, pos - size * 0.5, size, mat, _layer)
	body.add_child(col)
	add_child(body)


## Вид коробки. box_min и size нужны шейдеру для развёртки.
func _skin(body: Node3D, mesh: Mesh, offset: Vector3, box_min: Vector3, size: Vector3, mat: Material, layer: int) -> void:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.position = offset
	view.material_override = mat
	view.layers = WORLD_LAYER | layer
	view.set_instance_shader_parameter("box_min", box_min)
	view.set_instance_shader_parameter("box_size", size)
	body.add_child(view)
