extends Node3D
## Общее для всех стволов: материалы, детали, рукоять и спуск.
## Рукоять и спуск у всех на одном месте, поэтому правая рука подходит к любому.
## Ноль над спусковым крючком. Размеры в миллиметрах: u вперёд, v вверх, w вправо.

const Kit = preload("res://weapons/mesh_kit.gd")
const STEEL = preload("res://weapons/steel.gdshader")
const LENS = preload("res://weapons/lens.gdshader")
const VIEW_LAYER := 2 # отдельный слой: для оружия в руках свой свет
const VIEW_FOV := 52.0 # своя перспектива, чтобы широкий угол обзора не вытягивал оружие

var muzzle := Vector3(0, 0, -0.130)
var eject := Vector3(0.012, 0.012, -0.012)
var mag_axis := Vector3(0, -0.96, 0.27) # куда выходит магазин
var mag_base := Vector3(0, -0.125, 0.071) # пятка вставленного магазина
var travel := 0.040 # ход затвора
var solids := [] # цевьё для подбора левой руки: [полуширина, контур]
var support := Vector3.ZERO # где ладонь держит цевьё снизу; ноль: пистолетный хват
var sight := Vector3.ZERO # центр стекла коллиматора; ноль: его нет
var charge := {} # взвод левой рукой: at, palm, fingers

var slide := Node3D.new() # затвор, ходит при каждом выстреле
var handle := Node3D.new() # рукоятка, ходит только при взводе
var mag := Node3D.new()
var trigger := Node3D.new()
var hammer := Node3D.new()

var black := steel(Color(0.075, 0.08, 0.095), 0.30, 0.65, 1.0, 0.12)
var smooth := steel(Color(0.06, 0.064, 0.077), 0.33, 0.65, 0.42, 0.12) # для круглых деталей: потёртость кромок там легла бы пятнами
var frame := steel(Color(0.05, 0.053, 0.062), 0.46, 0.45, 0.8)
var bright := steel(Color(0.55, 0.57, 0.6), 0.2, 0.92, 0.0, 0.25)
var dark := steel(Color(0.004, 0.004, 0.005), 0.9, 0.0, 0.0)
var small := steel(Color(0.045, 0.047, 0.055), 0.36, 0.6, 1.0)
var brass := steel(Color(0.72, 0.42, 0.14), 0.24, 0.9, 0.0)
var mark := steel(Color(0.42, 0.45, 0.5), 0.5, 0.3, 0.0)
var plastic := steel(Color(0.028, 0.029, 0.034), 0.6, 0.0, 0.0)
var wood := steel(Color(0.30, 0.105, 0.032), 0.42, 0.0, 0.0, 0.0, Color.BLACK, 0.0, 1.0)
var dot := steel(Color(0.6, 1.0, 0.9), 0.5, 0.0, 0.0, 0.0, Color(0.3, 1.0, 0.85), 1.6)
var neon := steel(Color(0.01, 0.01, 0.01), 0.3, 0.0, 0.0, 0.0, Color(0.1, 0.94, 0.85), 1.5)
var red := steel(Color(0.5, 0.01, 0.01), 0.5, 0.0, 0.0, 0.0, Color(1.0, 0.05, 0.03), 0.5)


func _init() -> void:
	for n: Node3D in [slide, handle, mag, trigger, hammer]:
		add_child(n)


## Контур из чисел подряд: u, v, u, v...
func _poly(parent: Node3D, n: Array, width: float, bevel: float, mat: Material, w := 0.0) -> void:
	var pts := []
	for i in range(0, n.size(), 2):
		pts.append(Vector2(n[i], n[i + 1]))
	_part(parent, Kit.extrude(pts, width, bevel, w), smooth if mat == black and bevel >= 5.0 else mat)


func _box(parent: Node3D, u0: float, v0: float, u1: float, v1: float, width: float, bevel: float, mat: Material, w := 0.0) -> void:
	_poly(parent, [u0, v0, u1, v0, u1, v1, u0, v1], width, bevel, mat, w)


func _bar(parent: Node3D, n: Array, thick: float, width: float, bevel: float, mat: Material, w := 0.0) -> void:
	var pts := []
	for i in range(0, n.size(), 2):
		pts.append(Vector2(n[i], n[i + 1]))
	_part(parent, Kit.ribbon(Kit.curve(pts), thick, width, bevel, w), mat)


## Рукоять. tail: с хвостовиком над кистью, как у пистолетов. top: что над рукоятью.
func _grip(top: Array, mat: Material, width: float, tail: bool, low := -116.0) -> void:
	var back := [Vector2(-99, -111), Vector2(-91, -88), Vector2(-84, -64), Vector2(-78, -44)]
	back.append_array([Vector2(-80, -33), Vector2(-90, -24), Vector2(-93, -19), Vector2(-87, -14)] if tail else [Vector2(-76, -30), Vector2(-76, -20)])
	var front := [Vector2(-18, -29), Vector2(-24, -39), Vector2(-31, -56), Vector2(-36, -74), Vector2(-42, -96), Vector2(-46, -112)]
	_part(self, Kit.extrude(top + Kit.curve(front) + [Vector2(-50, low), Vector2(-96, low)] + Kit.curve(back), width, 3.6), mat)


## Щёчки рукояти с насечкой.
func _cheeks(mat: Material, w := 14.2) -> void:
	for s: float in [-w, w]:
		_part(self, Kit.extrude(Kit.curve([Vector2(-29, -40), Vector2(-50, -37.5), Vector2(-71, -40)]) + Kit.curve([Vector2(-78, -62), Vector2(-85, -86), Vector2(-91, -108)])
			+ Kit.curve([Vector2(-52, -109), Vector2(-45, -88), Vector2(-39, -68)]), 6.4, 2.8, s), mat)


func _guard(mat: Material, width := 10.0) -> void:
	_bar(self, [37, -23, 42.5, -34, 45, -47, 38, -57, 14, -60.5, -8, -58, -20, -50, -26, -40], 4.0, width, 1.7, mat)


func _trigger(mat: Material) -> void:
	trigger.position = Kit.to3(4, -25, 0)
	_bar(trigger, [0, 0, -3, -10, -2, -19, 3, -26], 4.2, 7.0, 1.6, mat)


func _hammer_ring() -> void:
	hammer.position = Kit.to3(-76, -9, 0)
	_bar(hammer, [2, 0, -4, 9, -11, 16], 6, 6, 1.4, small)
	_rod(hammer, Vector2(-11, 16), 0, 5, 6.4, true, small)
	_rod(hammer, Vector2(-11, 16), 0, 2.2, 6.8, true, dark)


## Рамка коллиматора со стеклом. at: центр стекла, half: полуширина и полувысота рамки, depth: длина вдоль ствола.
func _window(at: Vector2, half: Vector2, corner: float, thick: float, depth: float, mat: Material, glass: Dictionary) -> void:
	sight = Kit.to3(at.x, at.y, 0)
	var path := [Vector2(0.5, -half.y)]
	for i in 4:
		var c: Vector2 = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][i] * (half - Vector2.ONE * corner)
		for k in 7:
			path.append(c + Vector2.from_angle(PI / 2 * (i - 1 + k / 6.0)) * corner)
	path.append(Vector2(-0.5, -half.y))
	var rim := _part(self, Kit.ribbon(path, thick, depth, 0.9), mat)
	rim.position = sight
	rim.rotation.y = -PI / 2 # профиль рамки смотрит на стрелка
	_box(self, at.x - depth * 0.5 - 0.2, at.y - half.y - thick * 0.5 - 0.2, at.x + depth * 0.5 + 0.2, at.y - half.y + thick * 0.5 + 0.2, 7, 0.8, mat) # закрыть стык
	var m := ShaderMaterial.new()
	m.shader = LENS
	m.set_shader_parameter("fov_override", VIEW_FOV)
	for key: String in glass:
		m.set_shader_parameter(key, glass[key])
	var quad := QuadMesh.new()
	quad.size = (half * 2.0 - Vector2.ONE * thick * 0.6) * Kit.MM
	_part(self, quad, m).position = sight


## Кольцо вокруг оси ствола.
func _ring(parent: Node3D, at: Vector2, inner: float, outer: float, mat: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner * Kit.MM
	mesh.outer_radius = outer * Kit.MM
	var mi := _part(parent, mesh, mat)
	mi.position = Kit.to3(at.x, at.y, 0)
	mi.rotation.x = PI / 2


## Верхний патрон в магазине.
func _round(u: float, v: float, length := 18.0) -> void:
	_rod(mag, Vector2(u - length * 0.5, v), 0, 4.8, length, false, brass)
	var tip := SphereMesh.new()
	tip.radius = 0.0045
	tip.height = 0.018
	var mi := _part(mag, tip, brass)
	mi.position = Kit.to3(u, v, 0)
	mi.rotation.x = PI / 2


func _rubber() -> StandardMaterial3D:
	var m := metal(Color(0.035, 0.035, 0.04), 0.62, 0.0)
	m.normal_enabled = true
	m.normal_texture = _checker()
	m.normal_scale = 1.3
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 95.0
	return m


## Воронёный металл: краска, стёртая по кромкам, и отражение комнаты.
static func steel(color: Color, rough: float, metallic: float, wear: float, brushed := 0.0, glow := Color.BLACK, power := 0.0, grain := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STEEL
	m.set_shader_parameter("fov_override", VIEW_FOV)
	m.set_shader_parameter("paint", color)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metallic)
	m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("brushed", brushed)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("glow_power", power)
	m.set_shader_parameter("grain", grain)
	return m


## Материал, который рисуется со своей перспективой и не втыкается в стены.
static func metal(color: Color, rough: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	view_only(m)
	return m


static func view_only(m: BaseMaterial3D) -> void:
	m.use_fov_override = true
	m.fov_override = VIEW_FOV
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.35


static func _font() -> Font:
	var f := SystemFont.new() # у Bahnschrift контуры букв пересекаются, объёмными они не строятся
	f.font_names = PackedStringArray(["Arial", "sans-serif"])
	f.font_weight = 700
	return f


## Гравировка на обоих бортах затвора.
func _text(parent: Node3D, text: String, height: float, at: Vector2, mat: Material, w := 13.5) -> void:
	var mesh := TextMesh.new()
	mesh.text = text
	mesh.font = _font()
	mesh.font_size = 32
	mesh.depth = 0.02
	for s: float in [-1.0, 1.0]:
		var mi := _part(parent, mesh, mat)
		mi.position = Kit.to3(at.x, at.y, w * s)
		mi.rotation.y = PI / 2 * s
		mi.scale = Vector3.ONE * height * Kit.MM / (23.0 * mesh.pixel_size) # строить сразу мелкой нельзя: буквы с дырками пропадают


func _part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = VIEW_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Цилиндр: вдоль ствола или поперёк (across).
func _rod(parent: Node3D, at: Vector2, w: float, radius: float, length: float, across: bool, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * Kit.MM
	mesh.bottom_radius = radius * Kit.MM
	mesh.height = length * Kit.MM
	mesh.radial_segments = 28
	mesh.rings = 1
	var mi := _part(parent, mesh, smooth if mat == black else mat)
	mi.position = Kit.to3(at.x, at.y, w)
	mi.rotation = Vector3(0, 0, PI / 2) if across else Vector3(PI / 2, 0, 0)


## Насечка рукояти: ромбики, сделанные картой нормалей.
static func _checker() -> Texture2D:
	var size := 64
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var a := fposmod(float(x + y) / size * 4.0, 1.0) - 0.5
			var b := fposmod(float(x - y) / size * 4.0, 1.0) - 0.5
			var n := Vector3(-signf(a) * 0.45 - signf(b) * 0.45, -signf(a) * 0.45 + signf(b) * 0.45, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
