extends "res://tools/bake_optimus.gd"
## Собирает спецназовца: скелет и анимации берёт у готового стрелка, поверх манекена шьёт мягкую чёрную форму,
## лицо в балаклаве, шлем, бронежилет с подсумками, перчатки и берцы.
## Запуск: godot --headless --path game -s res://tools/bake_spetsnaz.gd
## Результат: res://enemies/model/spetsnaz.scn

const Kit = preload("res://weapons/mesh_kit.gd")
const TO := "res://enemies/model/spetsnaz.scn"
# Вид поверхности для шейдера (UV2.x). 0: снаряжение из плотной ткани, 1: огонёк.
const CLOTH := 2.0
const HELMET := 3.0
const FACE := 4.0
const LEATHER := 5.0
const LETTERS := 6.0
const EYE := 7.0

const EYE_AT := Vector2(0.0315, 1.708) # те же числа в gunner_skin.gdshader
const SKULL := Vector3(0, 0, 0.008)
const EGG := [[1.45, 0.070, 0.066, 0.082], [1.50, 0.061, 0.060, 0.072], [1.545, 0.059, 0.064, 0.070], [1.572, 0.061, 0.084, 0.074], [1.60, 0.068, 0.094, 0.082],
	[1.66, 0.077, 0.098, 0.099], [1.73, 0.081, 0.101, 0.107], [1.785, 0.072, 0.090, 0.094], [1.822, 0.047, 0.060, 0.064], [1.838, 0.008, 0.010, 0.010]]
const TORSO := ["spine_03", "spine_02", "spine_01", "clavicle_l", "clavicle_r"]


func _initialize() -> void:
	var root: Node = load(FROM).instantiate()
	sk = root.get_node("Skeleton3D")
	var view: MeshInstance3D = sk.get_node("Body")
	skin = view.skin
	var mesh := ArrayMesh.new()
	for s in 2:
		_copy_surface(_headless(view.mesh, s), 0, mesh)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	_uniform()
	_head()
	_helmet()
	_vest()
	_limbs()
	st.index() # общие вершины соседних треугольников хранятся один раз
	st.commit(mesh)
	for i in 3:
		mesh.surface_set_name(i, ["armor", "joints", "plates"][i])
	print("вершин: ", mesh.surface_get_array_len(2))
	view.mesh = mesh
	root.name = "Spetsnaz"
	var packed := PackedScene.new()
	packed.pack(root)
	print("сохранено: ", ResourceSaver.save(packed, TO, ResourceSaver.FLAG_COMPRESS))
	root.free()
	quit()


## Куртка, штаны и рукава: трубы, которые мягко гнутся вместе с суставами.
func _uniform() -> void:
	var up := Vector3.UP
	var fwd := Vector3.BACK
	var spine := func(y: float) -> Array:
		return _chain([["pelvis", 0.0], ["spine_01", 1.05], ["spine_02", 1.17], ["spine_03", 1.30]], y, 0.05)
	tube(Vector3(0, 0, -0.015), up, fwd, [[0.93, 0.165, 0.125, 0.125], [1.03, 0.152, 0.132, 0.106], [1.11, 0.140, 0.134, 0.095], [1.19, 0.130, 0.120, 0.090],
		[1.30, 0.150, 0.120, 0.110], [1.40, 0.155, 0.115, 0.120], [1.455, 0.130, 0.088, 0.108], [1.49, 0.082, 0.070, 0.086]], 0.93, 1.492, spine, CLOTH, 64, 44, 0.004, TORSO)
	tube(Vector3(0, 0, -0.03), up, fwd, [[0.85, 0.105, 0.075, 0.085], [0.90, 0.155, 0.110, 0.120], [0.97, 0.168, 0.130, 0.128], [1.04, 0.156, 0.142, 0.098]], 0.85, 1.04,
		func(_y: float) -> Array: return [["pelvis", 1.0]], CLOTH, 56, 14, 0.003)
	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var hip := _rest("thigh_" + s)
		var down := (_rest("foot_" + s) - hip).normalized()
		tube(hip, down, fwd, [[-0.05, 0.074, 0.090, 0.100], [0.05, 0.090, 0.096, 0.106], [0.2, 0.088, 0.093, 0.094], [0.34, 0.075, 0.080, 0.080], [0.41, 0.070, 0.078, 0.074],
			[0.5, 0.073, 0.072, 0.090], [0.58, 0.074, 0.072, 0.086], [0.625, 0.066, 0.064, 0.074], [0.645, 0.046, 0.046, 0.052]], -0.05, 0.645,
			func(t: float) -> Array: return _chain([["pelvis", 0.0], ["thigh_" + s, -0.01], ["calf_" + s, 0.40]], t, 0.05), CLOTH, 40, 60, 0.006)
		var arm := _rest("upperarm_" + s)
		tube(arm, Vector3(x, 0, 0), up, [[-0.075, 0.064, 0.044, 0.064], [-0.02, 0.073, 0.062, 0.076], [0.05, 0.070, 0.069, 0.074], [0.15, 0.062, 0.061, 0.064], [0.27, 0.057, 0.057, 0.057],
			[0.36, 0.060, 0.060, 0.062], [0.46, 0.051, 0.050, 0.052], [0.505, 0.045, 0.044, 0.045], [0.52, 0.034, 0.034, 0.034]], -0.075, 0.52,
			func(t: float) -> Array: return _chain([["spine_03", 0.0], ["clavicle_" + s, -0.07], ["upperarm_" + s, -0.01], ["lowerarm_" + s, 0.274]], t, 0.045), CLOTH, 36, 54, 0.005)


## Лицо под балаклавой: нос, брови, глазницы. Прорезь и веки рисует шейдер, сквозь веки видны настоящие глаза.
func _head() -> void:
	tube(SKULL, Vector3.UP, Vector3.BACK, EGG, 1.45, 1.836,
		func(y: float) -> Array: return _chain([["spine_03", 0.0], ["neck_01", 1.47], ["Head", 1.555]], y, 0.03), FACE, 104, 84, 0.0, [], _features)
	for x: float in [1.0, -1.0]:
		var ball := SphereMesh.new()
		ball.radius = 0.0125
		ball.height = 0.025
		ball.radial_segments = 24
		ball.rings = 12
		var z := SKULL.z + _face_depth(x * EYE_AT.x, EYE_AT.y) - 0.0118
		add_mesh(ball, Transform3D(Basis(), Vector3(x * EYE_AT.x, EYE_AT.y, z)), "Head", EYE)


func _features(a: float, y: float, r: float) -> float:
	if absf(a) > PI / 2:
		return 0.0
	var x := sin(a) * r
	var nose := exp(-pow(x / 0.0115, 2.0)) * smoothstep(1.632, 1.650, y) * smoothstep(1.722, 1.655, y) * 0.021
	nose += exp(-pow(x / 0.018, 2.0) - pow((y - 1.650) / 0.010, 2.0)) * 0.005
	var brow := exp(-pow((absf(x) - 0.028) / 0.020, 2.0) - pow((y - 1.730) / 0.008, 2.0)) * 0.004
	var socket := exp(-pow((absf(x) - EYE_AT.x) / 0.017, 2.0) - pow((y - EYE_AT.y) / 0.012, 2.0)) * 0.011
	var mouth := exp(-pow(x / 0.030, 2.0) - pow((y - 1.618) / 0.012, 2.0)) * 0.004
	var knit := 0.0045 * smoothstep(-0.05, 0.12, opening(x, y)) # ткань толще кожи
	return nose + brow - socket + mouth + knit


## Прорезь балаклавы: меньше нуля внутри. То же в шейдере.
static func opening(x: float, y: float) -> float:
	return pow(pow(absf(x) / 0.062, 4.0) + pow(absf(y - 1.7085) / 0.0215, 4.0), 0.25) - 1.0


func _face_depth(x: float, y: float) -> float:
	var a := 0.0
	var r := 0.1
	for i in 20:
		a = asin(clampf(x / r, -1.0, 1.0))
		r = _oval(EGG, y, a) + _features(a, y, _oval(EGG, y, a))
	return cos(a) * r


## Шлем: купол, спереди открыт до бровей, сбоку прикрывает уши, сзади спускается на затылок.
func _helmet() -> void:
	var mid := Vector3(0, 1.722, 0.0)
	var size := [0.111, 0.128, 0.132, 0.136] # вбок, вперёд, назад, вверх
	var low := func(a: float) -> float:
		var d := absf(rad_to_deg(wrapf(a, -PI, PI)))
		return lerpf(lerpf(1.748, 1.672, smoothstep(48.0, 78.0, d)), 1.640, smoothstep(105.0, 135.0, d))
	var nx := 72
	var ny := 22
	for layer: Array in [[0.0, false], [-0.010, true]]:
		var rows := []
		for j in ny + 1:
			var row := PackedVector3Array()
			for i in nx + 1:
				row.append(_dome(mid, size, TAU * i / nx, low, float(j) / ny, layer[0]))
			rows.append(row)
		sheet(rows, true, HELMET, func(_j: int) -> Array: return [["Head", 1.0]], layer[1])
	var rim := [] # окантовка
	for j in 9:
		var row := PackedVector3Array()
		for i in nx + 1:
			var a := TAU * i / nx
			var p := _dome(mid, size, a, low, 0.0, -0.005)
			var out := Vector3(sin(a), 0, cos(a))
			row.append(p + (out * cos(TAU * j / 8.0) + Vector3.UP * sin(TAU * j / 8.0)) * 0.0068)
		rim.append(row)
	sheet(rim, true, LEATHER, func(_j: int) -> Array: return [["Head", 1.0]], false, true)
	# Крепление ночника спереди, рельсы по бокам, липучка с огоньком сзади.
	block("Head", Vector3(0, 1.790, 0.114), Vector3(0.036, 0.040, 0.016), Vector3(-0.50, 0, 0), HELMET)
	block("Head", Vector3(0, 1.792, 0.122), Vector3(0.018, 0.024, 0.010), Vector3(-0.50, 0, 0), LEATHER)
	block("Head", Vector3(0, 1.742, -0.136), Vector3(0.050, 0.030, 0.008), Vector3(0.1, 0, 0), PLATE)
	block("Head", Vector3(0, 1.742, -0.141), Vector3(0.026, 0.010, 0.006), Vector3(0.1, 0, 0), GLOW)
	for x: float in [1.0, -1.0]:
		block("Head", Vector3(x * 0.112, 1.738, 0.004), Vector3(0.010, 0.020, 0.092), Vector3(0, 0, x * 0.10), LEATHER)
		for z: float in [-0.024, 0.004, 0.032]:
			block("Head", Vector3(x * 0.117, 1.739, z), Vector3(0.006, 0.010, 0.014), Vector3(0, 0, x * 0.10), HELMET)
		# Наушник и ремешок к подбородку.
		var cup := CylinderMesh.new()
		cup.top_radius = 0.027
		cup.bottom_radius = 0.031
		cup.height = 0.026
		add_mesh(cup, Transform3D(Basis(Vector3.BACK, -x * PI / 2), Vector3(x * 0.092, 1.668, 0.004)), "Head", LEATHER)
		for path: Array in [[Vector2(1.70, 62), Vector2(1.65, 54), Vector2(1.605, 40), Vector2(1.578, 16), Vector2(1.573, -2)], [Vector2(1.66, 112), Vector2(1.625, 78), Vector2(1.60, 46), Vector2(1.590, 36)]]:
			_strap(path, x)
	block("Head", Vector3(0, 1.577, 0.1), Vector3(0.036, 0.018, 0.012), Vector3(0.35, 0, 0), LEATHER)
	block("Head", Vector3(-0.098, 1.700, 0.062), Vector3(0.016, 0.016, 0.040), Vector3(0, 0.35, 0), LEATHER) # фонарик
	block("Head", Vector3(-0.091, 1.700, 0.082), Vector3(0.010, 0.010, 0.006), Vector3(0, 0.35, 0), GLOW)


func _dome(mid: Vector3, size: Array, a: float, low: Callable, k: float, lift: float) -> Vector3:
	var top: float = size[3] + lift
	var from := asin(clampf((float(low.call(a)) - mid.y) / top, -1.0, 1.0))
	var e := lerpf(from, PI / 2, k)
	var deep: float = (size[1] if cos(a) > 0.0 else size[2]) + lift
	var wide: float = size[0] + lift
	var r := pow(pow(absf(cos(a)) / deep, 2.3) + pow(absf(sin(a)) / wide, 2.3), -1.0 / 2.3)
	var c := cos(e) if e > 0.0 else lerpf(1.0, cos(e), 0.4) # ниже середины почти отвесно
	return mid + Vector3(sin(a) * r * c, sin(e) * top, cos(a) * r * c)


## Ремешок по лицу: точки [высота, угол].
func _strap(path: Array, x: float) -> void:
	var line := Kit.curve(path, 6)
	var pts := PackedVector3Array()
	var outs := PackedVector3Array()
	for q: Vector2 in line:
		var a := deg_to_rad(q.y) * x
		var r := _oval(EGG, q.x, a) + _features(a, q.x, _oval(EGG, q.x, a)) + 0.0035
		pts.append(SKULL + Vector3(sin(a) * r, q.x, cos(a) * r))
		outs.append(Vector3(sin(a), 0, cos(a)))
	var rows := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in pts.size():
		var go := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := outs[i].cross(go).normalized() * 0.0065
		for k in 4:
			rows[k].append(pts[i] + side * [-1.0, -0.8, 0.8, 1.0][k] + outs[i] * [-0.004, 0.001, 0.001, -0.004][k])
	sheet(rows, false, PLATE, func(_j: int) -> Array: return [["Head", 1.0]], false, false, outs[outs.size() / 2])


## Бронежилет: плиты, камербанд, лямки, подсумки, рация, ранец с надписью.
func _vest() -> void:
	var up := Vector3.UP
	var fwd := Vector3.BACK
	var body := Vector3(0, 0, -0.005)
	var belly := ["spine_01", "spine_02", "spine_03"]
	plate("spine_02", belly, body, up, fwd, 1.10, 1.235, func(_s: float) -> Vector2: return Vector2(-180, 180), 0.026, PLATE, 60, 8)
	plate("spine_03", TORSO, body, up, fwd, 1.16, 1.445, func(s: float) -> Vector2: return Vector2(-1, 1) * lerpf(80, 40, smoothstep(0.45, 1.0, s)), 0.038, PLATE, 28, 18)
	plate("spine_03", TORSO, body, up, fwd, 1.16, 1.465, func(s: float) -> Vector2: return Vector2(180, 180) + Vector2(-1, 1) * lerpf(76, 44, smoothstep(0.5, 1.0, s)), 0.034, PLATE, 28, 18)
	for i in 3: # стропы на груди
		plate("spine_03", TORSO, body, up, fwd, 1.275 + i * 0.028, 1.285 + i * 0.028, func(_s: float) -> Vector2: return Vector2(-60, 60), 0.0415, LEATHER, 20, 2)
	for x: float in [1.0, -1.0]:
		_shoulder(x * 0.092)
	# Воротник.
	plate("spine_03", TORSO + ["neck_01"], Vector3(0, 0, -0.012), up, fwd, 1.462, 1.498, func(_s: float) -> Vector2: return Vector2(-180, 180), 0.014, CLOTH, 40, 4)
	# Магазины на животе.
	for i: int in [-1, 0, 1]:
		var a := i * 0.52
		var at := Vector3(sin(a) * 0.170, 1.185, cos(a) * 0.170 - 0.004)
		block("spine_02", at, Vector3(0.070, 0.125, 0.036), Vector3(0, a, 0), PLATE, 0.007)
		block("spine_02", at + Vector3(0, 0.050, 0) + Vector3(sin(a), 0, cos(a)) * 0.004, Vector3(0.074, 0.040, 0.038), Vector3(0, a, 0), PLATE, 0.006)
		block("spine_02", at + Vector3(0, 0.036, 0) + Vector3(sin(a), 0, cos(a)) * 0.024, Vector3(0.018, 0.030, 0.004), Vector3(0, a, 0), LEATHER, 0.0015)
	# Нашивка на груди.
	block("spine_03", Vector3(0, 1.395, 0.166), Vector3(0.140, 0.040, 0.030), Vector3(-0.22, 0, 0), PLATE, 0.004)
	letters("spine_03", "СПЕЦНАЗ", 0.0205, Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 1.3985, 0.1815)))
	# Рация слева с антенной и гранаты справа.
	block("spine_03", Vector3(0.128, 1.345, 0.142), Vector3(0.044, 0.090, 0.034), Vector3(-0.1, 0.62, 0), PLATE, 0.006)
	block("spine_03", Vector3(0.132, 1.398, 0.136), Vector3(0.034, 0.030, 0.024), Vector3(-0.1, 0.62, 0), LEATHER, 0.004)
	_stick("spine_03", Vector3(0.142, 1.40, 0.126), Vector3(0.150, 1.53, 0.105), 0.0035)
	for i in 2:
		_stick("spine_03", Vector3(-0.108 - i * 0.034, 1.315, 0.166 - i * 0.026), Vector3(-0.108 - i * 0.034, 1.385, 0.160 - i * 0.026), 0.0155)
	# Ранец: плоская спина с надписью.
	block("spine_03", Vector3(0, 1.315, -0.178), Vector3(0.235, 0.270, 0.066), Vector3(0.03, 0, 0), PLATE, 0.014)
	block("spine_03", Vector3(0, 1.235, -0.212), Vector3(0.180, 0.100, 0.030), Vector3(0.03, 0, 0), PLATE, 0.010)
	block("spine_03", Vector3(0, 1.378, -0.210), Vector3(0.214, 0.056, 0.010), Vector3(0.03, 0, 0), LEATHER, 0.003)
	letters("spine_03", "СПЕЦНАЗ", 0.032, Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.03), Vector3(0, 1.378, -0.2162)))
	# Пояс.
	var hips := Vector3(0, 0, -0.03)
	plate("pelvis", ["pelvis", "spine_01"], hips, up, fwd, 0.985, 1.032, func(_s: float) -> Vector2: return Vector2(-180, 180), 0.026, LEATHER, 56, 3)
	block("pelvis", Vector3(0, 1.008, 0.128), Vector3(0.052, 0.040, 0.016), Vector3.ZERO, HELMET, 0.004)
	for row: Array in [[78, 0.060, 0.100], [112, 0.066, 0.085], [150, 0.080, 0.080], [-112, 0.070, 0.095], [-150, 0.080, 0.080]]:
		var a := deg_to_rad(row[0])
		var r := 1.0 / sqrt(pow(sin(a) / 0.186, 2.0) + pow(cos(a) / 0.142, 2.0))
		block("pelvis", hips + Vector3(sin(a) * r, 0.985, cos(a) * r), Vector3(row[1], row[2], 0.044), Vector3(0, a, 0), PLATE, 0.008)


## Лямка бронежилета через плечо.
func _shoulder(x: float) -> void:
	var c := Vector3(x, 1.36, -0.01)
	var rows := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var radii := PackedFloat32Array()
	for i in 25:
		var a := lerpf(-1.25, 1.25, i / 24.0)
		radii.append(maxf(_reach(TORSO + ["neck_01"], c, Vector3(0, cos(a), -sin(a))), 0.095))
	for pass_i in 4:
		var next := radii.duplicate()
		for i in range(1, 24):
			next[i] = maxf((radii[i - 1] + radii[i] + radii[i + 1]) / 3.0, radii[i] - 0.004)
		radii = next
	for i in 25:
		var a := lerpf(-1.25, 1.25, i / 24.0)
		var d := Vector3(0, cos(a), -sin(a))
		for k in 4:
			rows[k].append(c + Vector3([-0.029, -0.026, 0.026, 0.029][k], 0, 0) + d * (radii[i] + [0.004, 0.026, 0.026, 0.004][k]))
	sheet(rows, false, PLATE, func(_j: int) -> Array: return [["spine_03", 1.0]], false, false, Vector3.UP)


## Наколенники, налокотники, берцы, перчатки, кобура.
func _limbs() -> void:
	var up := Vector3.UP
	var fwd := Vector3.BACK
	var all := Vector2(-180, 180)
	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var arm := _rest("upperarm_" + s)
		var elbow := _rest("lowerarm_" + s)
		var wrist := _rest("hand_" + s)
		var out := Vector3(x, 0, 0)
		# Нашивка на плече с огоньком: по нему видно, чей это боец.
		block("upperarm_" + s, arm + Vector3(x * 0.075, 0.069, 0), Vector3(0.075, 0.012, 0.055), Vector3(0, 0, -x * 0.04), PLATE, 0.003)
		block("upperarm_" + s, arm + Vector3(x * 0.075, 0.075, 0), Vector3(0.050, 0.006, 0.012), Vector3(0, 0, -x * 0.04), GLOW, 0.002)
		# Налокотник: локоть в позе покоя смотрит назад.
		shell("lowerarm_" + s, [], elbow, out, Vector3.FORWARD, round_rings([[-0.055, 0.056], [-0.03, 0.070], [0.0, 0.076], [0.04, 0.072], [0.07, 0.060]]), -0.052, 0.066, Vector2(-62, 62), LEATHER, 18, 12)
		# Манжета перчатки.
		shell("hand_" + s, [], wrist, out, up, round_rings([[-0.045, 0.043], [-0.02, 0.041], [0.012, 0.037]]), -0.042, 0.012, all, LEATHER, 28, 6)
		plate("hand_" + s, ["hand_" + s], wrist, out, up, 0.022, 0.085, func(_q: float) -> Vector2: return Vector2(-52, 52), 0.007, PLATE, 12, 6)

		var hip := _rest("thigh_" + s)
		var knee := _rest("calf_" + s)
		var ankle := _rest("foot_" + s)
		var a := (ankle - knee).normalized()
		shell("calf_" + s, [], knee, a, fwd, [[-0.08, 0.052, 0.074, 0.05], [-0.04, 0.066, 0.094, 0.05], [0.0, 0.070, 0.100, 0.05], [0.05, 0.066, 0.093, 0.05], [0.085, 0.054, 0.076, 0.05]], -0.078, 0.083, Vector2(-66, 66), LEATHER, 22, 16)
		shell("calf_" + s, [], knee, a, fwd, [[-0.05, 0.060, 0.094, 0.05], [0.0, 0.066, 0.105, 0.05], [0.05, 0.060, 0.094, 0.05]], -0.036, 0.040, Vector2(-34, 34), HELMET, 14, 8)
		for t: float in [-0.052, 0.050]:
			shell("calf_" + s if t > 0.0 else "thigh_" + s, [], knee, a, fwd, [[-0.08, 0.079, 0.084, 0.084], [0.08, 0.077, 0.079, 0.094]], t - 0.009, t + 0.009, all, PLATE, 36, 2)
		# Карман на бедре.
		block("thigh_" + s, hip + Vector3(x * 0.090, -0.235, 0.0), Vector3(0.026, 0.135, 0.115), Vector3(0, 0, x * 0.03), CLOTH, 0.009)
		block("thigh_" + s, hip + Vector3(x * 0.093, -0.180, 0.0), Vector3(0.027, 0.036, 0.120), Vector3(0, 0, x * 0.03), CLOTH, 0.006)
		# Берцы: голенище со шнуровкой, ступня, подошва.
		shell("calf_" + s, [], ankle, up, fwd, [[-0.02, 0.046, 0.055, 0.052], [0.06, 0.047, 0.050, 0.054], [0.13, 0.052, 0.053, 0.063], [0.20, 0.056, 0.056, 0.068]], -0.02, 0.20, all, LEATHER, 36, 14)
		for i in 7:
			var y := 0.004 + i * 0.027
			block("calf_" + s, ankle + Vector3(0, y, 0.0545), Vector3(0.040, 0.005, 0.010), Vector3(0, 0, 0.14 if i % 2 else -0.14), PLATE, 0.0015)
		var sole := Vector3(ankle.x, 0.018, ankle.z)
		shell("foot_" + s, ["foot_" + s], sole, fwd, up, [[-0.075, 0.042, 0.070, 0.012], [-0.02, 0.048, 0.105, 0.012], [0.04, 0.050, 0.096, 0.012], [0.10, 0.053, 0.066, 0.012], [0.155, 0.054, 0.054, 0.012]], -0.072, 0.152, Vector2(-92, 92), LEATHER, 24, 16)
		shell("ball_" + s, ["ball_" + s], sole, fwd, up, [[0.14, 0.054, 0.056, 0.012], [0.20, 0.051, 0.050, 0.012], [0.240, 0.038, 0.036, 0.012], [0.262, 0.010, 0.012, 0.010]], 0.145, 0.262, Vector2(-92, 92), LEATHER, 24, 10)
		block("foot_" + s, sole + Vector3(0, -0.006, 0.036), Vector3(0.096, 0.024, 0.222), Vector3.ZERO, PLATE, 0.008)
		block("ball_" + s, sole + Vector3(0, -0.006, 0.190), Vector3(0.078, 0.024, 0.108), Vector3.ZERO, PLATE, 0.010)
	# Кобура на правом бедре.
	var side := _rest("thigh_r") + Vector3(-0.112, -0.10, 0.02)
	block("thigh_r", side, Vector3(0.036, 0.150, 0.060), Vector3(0.08, 0, 0), LEATHER, 0.008)
	block("thigh_r", side + Vector3(0, 0.090, -0.020), Vector3(0.026, 0.060, 0.034), Vector3(0.30, 0, 0), HELMET, 0.006)
	for y: float in [-0.05, 0.03]:
		shell("thigh_r", [], _rest("thigh_r"), Vector3.DOWN, fwd, [[0.0, 0.098, 0.103, 0.112], [0.2, 0.096, 0.101, 0.103]], 0.10 - y - 0.012, 0.10 - y + 0.012, all, PLATE, 40, 2)


# --- Кройка ---

## Веса костей вдоль оси: каждая кость начинается со своего места, переход шириной 2 * soft.
func _chain(list: Array, t: float, soft: float) -> Array:
	var out := [[list[0][0], 1.0]]
	for i in range(1, list.size()):
		var k := smoothstep(list[i][1] - soft, list[i][1] + soft, t)
		for w: Array in out:
			w[1] *= 1.0 - k
		out.append([list[i][0], k])
	return out.filter(func(w: Array) -> bool: return w[1] > 0.001)


func _oval(rings: Array, t: float, a: float) -> float:
	var size := _section(rings, t)
	var deep := size.y if cos(a) > 0.0 else size.z
	return pow(pow(absf(cos(a)) / deep, 2.2) + pow(absf(sin(a)) / size.x, 2.2), -1.0 / 2.2)


## Труба по сечениям. weights: веса костей в точке оси, folds: глубина складок, over: не глубже манекена, shape: рельеф.
func tube(base: Vector3, along: Vector3, front: Vector3, rings: Array, from: float, to: float, weights: Callable, kind: float,
		nx: int, ny: int, folds := 0.0, over := [], shape := Callable()) -> void:
	var side := along.cross(front).normalized()
	if side.x < 0.0:
		side = -side # угол растёт к левой руке, рельеф лица симметричен
	var rows := []
	var ts := PackedFloat32Array()
	for j in ny + 1:
		var t := lerpf(from, to, float(j) / ny)
		ts.append(t)
		var row := PackedVector3Array()
		for i in nx + 1:
			var a := TAU * (i % nx) / nx
			if a > PI:
				a -= TAU
			var d := front * cos(a) + side * sin(a)
			var r := _oval(rings, t, a)
			if not over.is_empty():
				r = maxf(r, _reach(over, base + along * t, d) + 0.007)
			if shape.is_valid():
				r += shape.call(a, t, r)
			if folds > 0.0: # косые складки разной ширины
				var f := sin(t * 58.0 + 2.2 * sin(a + base.x * 9.0) + 1.3 * sin(a * 2.0 + t * 11.0)) * 0.6
				f += sin(t * 103.0 - 2.6 * sin(a + 1.9) + a * 2.0) * 0.4
				r += (f * 0.75 - 0.1) * folds
			row.append(base + along * t + d * r)
		rows.append(row)
	sheet(rows, true, kind, func(j: int) -> Array: return weights.call(ts[j]))


## Гладкая поверхность по сетке точек. closed: столбцы замкнуты в кольцо, ring: строки тоже.
func sheet(rows: Array, closed: bool, kind: float, weights: Callable, inside := false, ring := false, out := Vector3.ZERO) -> void:
	var h := rows.size()
	var w: int = rows[0].size()
	var normals := []
	var sum := 0.0
	for j in h:
		var row := PackedVector3Array()
		var mid := Vector3.ZERO
		for p: Vector3 in rows[j]:
			mid += p / w
		for i in w:
			var left: int = i - 1 if i > 0 else (w - 2 if closed else 0)
			var right: int = i + 1 if i < w - 1 else (1 if closed else w - 1)
			var under: int = j - 1 if j > 0 else (h - 2 if ring else 0)
			var over: int = j + 1 if j < h - 1 else (1 if ring else h - 1)
			var n: Vector3 = (rows[j][right] - rows[j][left]).cross(rows[over][i] - rows[under][i])
			if n.length_squared() < 1e-16:
				n = rows[j][i] - rows[h / 2][i]
			n = n.normalized()
			row.append(n)
			if ring: # наружу от середины шнура
				var core := Vector3.ZERO
				for k in h - 1:
					core += rows[k][i] / (h - 1)
				sum += n.dot((rows[j][i] - core).normalized())
			else:
				sum += n.dot(out if out != Vector3.ZERO else (rows[j][i] - mid).normalized())
		normals.append(row)
	var turn := -1.0 if (sum < 0.0) != inside else 1.0
	for j in h - 1:
		for i in w - 1:
			for tri: Array in [[[j, i], [j, i + 1], [j + 1, i + 1]], [[j, i], [j + 1, i + 1], [j + 1, i]]]:
				var p := tri.map(func(c: Array) -> Vector3: return rows[c[0]][c[1]])
				var face: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
				if face.length_squared() < 1e-16:
					continue
				var lead: Vector3 = (normals[tri[0][0]][tri[0][1]] + normals[tri[1][0]][tri[1][1]] + normals[tri[2][0]][tri[2][1]]) * turn
				if face.dot(lead) < 0.0:
					tri = [tri[0], tri[2], tri[1]]
				for c: Array in tri:
					_vertex(rows[c[0]][c[1]], normals[c[0]][c[1]] * turn, Vector2(float(c[1]) / (w - 1), float(c[0]) / (h - 1)), kind, weights.call(c[0]))


func _vertex(p: Vector3, n: Vector3, uv: Vector2, kind: float, weights: Array) -> void:
	var bones := PackedInt32Array([0, 0, 0, 0])
	var parts := PackedFloat32Array([0, 0, 0, 0])
	for i in mini(weights.size(), 4):
		bones[i] = _bind(weights[i][0])
		parts[i] = weights[i][1]
	st.set_normal(n)
	st.set_uv(uv)
	st.set_uv2(Vector2(kind, 0.0))
	st.set_custom(0, Color(p.x, p.y, p.z))
	st.set_bones(bones)
	st.set_weights(parts)
	st.add_vertex(p)


var _binds := {}


func _bind(bone: String) -> int:
	if not _binds.has(bone):
		for i in skin.get_bind_count():
			var n := skin.get_bind_name(i)
			if n == StringName(bone) or (n == &"" and skin.get_bind_bone(i) == sk.find_bone(bone)):
				_binds[bone] = i
	return _binds[bone]


## Готовая сетка, жёстко привязанная к кости.
func add_mesh(mesh: Mesh, at: Transform3D, bone: String, kind: float) -> void:
	var weights := [[bone, 1.0]]
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for i in idx:
			_vertex(at * v[i], (at.basis.inverse().transposed() * n[i]).normalized(), Vector2(0.5, 0.5), kind, weights)


## Брусок со скруглёнными краями. size: ширина, высота, глубина в метрах.
func block(bone: String, at: Vector3, size: Vector3, turn: Vector3, kind: float, bevel := 0.003) -> void:
	var s := size / Kit.MM * 0.5
	var c := bevel / Kit.MM
	var pts := []
	for i in 4:
		var corner: Vector2 = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][i]
		for k in 4:
			pts.append(corner * (Vector2(s.z, s.y) - Vector2.ONE * c) + Vector2.from_angle(PI / 2 * (i - 1 + k / 3.0)) * c)
	add_mesh(Kit.extrude(pts, size.x / Kit.MM, c * 0.9), Transform3D(Basis.from_euler(turn), at), bone, kind)


func _stick(bone: String, from: Vector3, to: Vector3, radius: float) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = from.distance_to(to) + radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 4
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	add_mesh(mesh, Transform3D(Basis(x, y, x.cross(y)), (from + to) * 0.5), bone, LEATHER)


func letters(bone: String, text: String, height: float, at: Transform3D) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial", "sans-serif"])
	font.font_weight = 700
	var mesh := TextMesh.new()
	mesh.text = text
	mesh.font = font
	mesh.font_size = 32
	mesh.depth = 0.02
	add_mesh(mesh, at * Transform3D(Basis().scaled(Vector3.ONE * height / (23.0 * mesh.pixel_size)), Vector3.ZERO), bone, LETTERS)
