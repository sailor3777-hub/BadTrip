extends Node3D
## Модель по пропорциям Beretta 92: открытый сверху затвор, ствол, рукоять со щёчками.
## Ноль модели на оси ствола, над спусковым крючком.

const Kit = preload("res://weapons/mesh_kit.gd")
const VIEW_LAYER := 2 # отдельный слой: для оружия в руках свой свет
const VIEW_FOV := 52.0 # своя перспектива, чтобы широкий угол обзора не вытягивал пистолет
const MUZZLE := Vector3(0, 0, -0.130)
const EJECT := Vector3(0.012, 0.012, -0.012)
const MAG_AXIS := Vector3(0, -0.96, 0.27)
const SLIDE_TRAVEL := 0.040

var slide := Node3D.new()
var mag := Node3D.new()
var trigger := Node3D.new()
var hammer := Node3D.new()


func _init() -> void:
	var black := metal(Color(0.12, 0.125, 0.14), 0.38, 0.5)
	var frame := metal(Color(0.085, 0.09, 0.1), 0.5, 0.4)
	var steel := metal(Color(0.55, 0.57, 0.6), 0.25, 0.85)
	var dark := metal(Color(0.004, 0.004, 0.005), 0.9, 0.0)
	var grip := metal(Color(0.05, 0.05, 0.053), 0.7, 0.0)
	grip.normal_enabled = true
	grip.normal_texture = _checker()
	grip.normal_scale = 1.6
	grip.uv1_triplanar = true
	grip.uv1_scale = Vector3.ONE * 60.0
	var dot := metal(Color(0.6, 1.0, 0.9), 0.5, 0.0)
	dot.emission_enabled = true
	dot.emission = Color(0.3, 1.0, 0.85)
	dot.emission_energy_multiplier = 1.6

	for n: Node3D in [slide, mag, trigger, hammer]:
		add_child(n)

	# Затвор с вырезом сверху, в котором виден ствол.
	_part(slide, Kit.extrude([
		Vector2(-76, -11), Vector2(122, -11), Vector2(122, 9), Vector2(119, 13), Vector2(98, 13),
		Vector2(90, 0), Vector2(26, 0), Vector2(16, 13), Vector2(-70, 13), Vector2(-76, 6)], 27, 2.2), black)
	for i in 8:
		var u := -70.0 + i * 3.6
		for w: float in [-13.6, 13.6]:
			_part(slide, Kit.extrude([Vector2(u, -7), Vector2(u + 1.7, -7), Vector2(u + 3.2, 8), Vector2(u + 1.5, 8)], 1.0, 0.3, w), black)
	for w: float in [-15.0, 15.0]:
		_part(slide, Kit.ribbon([Vector2(-36, 5), Vector2(-28, 4), Vector2(-19, 0)], 5, 3.4, 0.8, w), frame)
		_rod(slide, Vector2(-35, 5), w, 4.2, 4.0, true, frame)
	_part(slide, Kit.extrude([Vector2(103, 12), Vector2(117, 12), Vector2(114, 17.5), Vector2(107, 17.5)], 3.6, 0.6), black)
	_rod(slide, Vector2(106.6, 15.6), 0, 1.1, 1.0, false, dot)
	for w: float in [-5.6, 5.6]:
		_part(slide, Kit.extrude([Vector2(-68, 12), Vector2(-55, 12), Vector2(-58, 18), Vector2(-67, 18)], 6.6, 0.8, w), black)
		_rod(slide, Vector2(-67.2, 15.4), w, 1.2, 1.0, false, dot)
	# Экстрактор справа.
	_part(slide, Kit.extrude([Vector2(-12, 3), Vector2(13, 3), Vector2(13, 7), Vector2(-12, 7)], 1.4, 0.4, 13.4), steel)

	# Ствол и направляющая пружины.
	_rod(self, Vector2(69, 0), 0, 7.0, 118, false, steel)
	_rod(self, Vector2(128.2, 0), 0, 4.6, 0.6, false, dark)
	_rod(slide, Vector2(122.2, -6.6), 0, 3.2, 0.8, false, steel)

	# Рамка вместе с рукоятью.
	_part(self, Kit.extrude([
		Vector2(-78, -11), Vector2(98, -11), Vector2(98, -16), Vector2(88, -25), Vector2(30, -27), Vector2(-18, -29),
		Vector2(-23, -38), Vector2(-35, -70), Vector2(-46, -112), Vector2(-50, -116), Vector2(-96, -116), Vector2(-99, -111),
		Vector2(-85, -66), Vector2(-77, -42), Vector2(-79, -32), Vector2(-91, -23), Vector2(-92, -18), Vector2(-86, -14)], 25, 2.4), frame)
	for w: float in [-14.4, 14.4]:
		_part(self, Kit.extrude([
			Vector2(-28, -38), Vector2(-70, -38), Vector2(-79, -66), Vector2(-92, -109), Vector2(-51, -109), Vector2(-40, -70)], 5.6, 1.8, w), grip)
		for c: Vector2 in [Vector2(-48, -45), Vector2(-72, -102)]:
			_rod(self, c, w * 1.17, 3.4, 1.4, true, steel)
			_rod(self, c, w * 1.21, 1.7, 1.2, true, dark)
		_rod(self, Vector2(-60, -73), w * 1.17, 6.0, 1.0, true, black)
	_part(self, Kit.ribbon([
		Vector2(38, -23), Vector2(43, -34), Vector2(45, -48), Vector2(39, -57), Vector2(12, -60),
		Vector2(-8, -58), Vector2(-20, -50), Vector2(-26, -40)], 4.2, 11, 1.2), frame)
	# Затворная задержка, рычаг разборки, кнопка магазина.
	_part(self, Kit.ribbon([Vector2(-34, -15), Vector2(-8, -16), Vector2(22, -17)], 5, 2.6, 0.7, -13.4), black)
	_rod(self, Vector2(36, -18), -13.2, 4.6, 3.0, true, black)
	_rod(self, Vector2(-24, -36), -13.4, 3.6, 3.4, true, black)

	trigger.position = Kit.to3(4, -25, 0)
	_part(trigger, Kit.ribbon([Vector2(0, 0), Vector2(-3, -10), Vector2(-2, -19), Vector2(3, -26)], 4.2, 7.5, 1.0), black)
	hammer.position = Kit.to3(-76, -9, 0)
	_part(hammer, Kit.ribbon([Vector2(2, 0), Vector2(-4, 9), Vector2(-11, 16)], 6, 7, 1.2), black)
	_rod(hammer, Vector2(-11, 16), 0, 5, 7, true, black)

	_part(mag, Kit.extrude([Vector2(-34, -36), Vector2(-62, -36), Vector2(-91, -117), Vector2(-52, -117)], 19, 1.5), steel)
	_part(mag, Kit.extrude([Vector2(-43, -116), Vector2(-99, -116), Vector2(-101, -121), Vector2(-98, -124), Vector2(-44, -124)], 30, 2.2), black)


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
	var mi := _part(parent, mesh, mat)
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
