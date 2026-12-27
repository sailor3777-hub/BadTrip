extends "res://tools/rocketbox.gd"
## Собирает девушку-киборга (чёрный и белый костюм красит шейдер).
## Скелет, анимации и кисти берёт у готового стрелка, тело и костюм шьёт заново по женской фигуре,
## голову, шею и волосы берёт у женщины из Microsoft Rocketbox (MIT).
## Исходники (в git их нет): art_source/rocketbox/Female_Adult_05.
## Запуск: godot --headless --path game -s res://tools/bake_girl.gd
## Результат: res://enemies/model/kiborg.scn. Ковбойшу собирает bake_cowgirl.gd.
## Поверхности: 0 и 1 кисти, 2 костюм и железо, 3 голова, 4 волосы и ресницы.

# Вид поверхности для шейдера (UV2.x), 0 пластина, 1 огонёк. Те же числа в gunner_skin.gdshader.
const SUIT := 2.0
const STEEL := 8.0
const COLLAR := 14.0 # сегменты воротника
const FACE_PLATE := 15.0 # железо на лице, в UV2.y расстояние до края
const Sdf = preload("res://tools/mesh_sdf.gd")
const SHADER := "res://enemies/girl_skin.gdshader"
const NECK_CUT := 0.020
const HEAD_DZ := 0.040 # голова исходника сдвинута назад относительно нашей шеи
const NECK_MID := -0.012 # z оси шеи
const NECK_FROM := 1.47 # ниже кожи нет: там костюм
const EYE_HOLE := Vector3(-0.0317, 1.6857, 0.0) # правый глаз: пластина его обходит
# Очертание пластины на правой половине: [угол вокруг головы от носа в градусах, высота].
const PLATE_EDGE := [Vector2(7, 1.699), Vector2(15, 1.714), Vector2(34, 1.719), Vector2(56, 1.727), Vector2(76, 1.716), Vector2(80, 1.690),
	Vector2(66, 1.676), Vector2(50, 1.668), Vector2(40, 1.645), Vector2(27, 1.640), Vector2(17, 1.658), Vector2(8, 1.678)]
# Ракурс для расстояний по пластине: метров в одном градусе.
const PER_DEGREE := 0.0015
# Туловище: [высота, полуширина, вперёд, назад].
const BODY := [[0.845, 0.060, 0.050, 0.060], [0.89, 0.130, 0.086, 0.108], [0.95, 0.156, 0.098, 0.124], [1.02, 0.138, 0.096, 0.100],
	[1.09, 0.110, 0.091, 0.078], [1.16, 0.105, 0.090, 0.076], [1.23, 0.116, 0.097, 0.086], [1.30, 0.130, 0.116, 0.096],
	[1.37, 0.140, 0.102, 0.100], [1.43, 0.146, 0.082, 0.096], [1.465, 0.120, 0.064, 0.082], [1.492, 0.060, 0.048, 0.062], [1.51, 0.030, 0.034, 0.042]]
const MID := Vector3(0, 0, -0.015)

var uv_size := Vector2.ONE
var uv_id := 0.0
var neck_cut := 0.0 # опускает верх туловища
var skull: Array # вершины и номера головы: по ним садятся воротник и железо


func _initialize() -> void:
	_build()
	quit()


func _build() -> void:
	var root := _open()
	var view: MeshInstance3D = sk.get_node("Body")
	var mesh := ArrayMesh.new()
	for i in 2:
		_copy_surface(_hands(view.mesh, i), 0, mesh)
	var source := _source("Female_Adult_05", "f005")
	var model: MeshInstance3D = source[1]
	var head := ArrayMesh.new()
	for i in [1, 2]:
		_move_surface(model, i, head)
	var skin_part := _fit_neck(head.surface_get_arrays(0))
	skull = [skin_part[Mesh.ARRAY_VERTEX], skin_part[Mesh.ARRAY_INDEX]]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	neck_cut = NECK_CUT
	_torso()
	neck_cut = 0.0
	_legs()
	_kiborg()
	_collar()
	_face_plate(skin_part)
	_temple()
	st.index()
	st.commit(mesh)
	var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, skin_part, [], {}, flags)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head.surface_get_arrays(1), [], {}, flags)
	_materials(mesh)
	var total := 0
	for i in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(i) / 3
		mesh.surface_set_name(i, ["armor", "joints", "body", "head", "hair"][i])
	view.mesh = mesh
	root.name = "Kiborg"
	var packed := PackedScene.new()
	packed.pack(root)
	print("треугольников ", total, " сохранено: ", ResourceSaver.save(packed, "res://enemies/model/kiborg.scn", ResourceSaver.FLAG_COMPRESS))
	root.free()
	source[0].free()


func _materials(mesh: ArrayMesh) -> void:
	var shader: Shader = load(SHADER)
	var sets := {
		3: [_texture(_tga("head_color", 2048)), _texture(_tga("head_normal", 1024), true), _texture(_tga("head_specular", 512))],
		4: [_texture(_tga("opacity_color", 1024))],
	}
	for i in mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("part", i)
		var images: Array = sets.get(i, [])
		for k in images.size():
			m.set_shader_parameter(["albedo_tex", "normal_tex", "spec_tex"][k], images[k])
		mesh.surface_set_material(i, m)


# --- Голова из Rocketbox ---

func _tuck(_s: int, p: Vector3) -> Vector3:
	return p + Vector3(0, 0, HEAD_DZ)


## Декольте и грудь исходника не нужны: там костюм.
func _drop(s: int, p: Vector3) -> bool:
	return s == 1 and p.y < NECK_FROM


## Докуда достаёт голова от оси шеи на высоте y в сторону угла a (не дальше reach).
func _neck_reach(v: PackedVector3Array, idx: PackedInt32Array, y: float, a: float, reach: float) -> float:
	var from := Vector3(0, y, NECK_MID)
	var way := Vector3(sin(a), 0, cos(a))
	var found := 0.0
	for i in range(0, idx.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, v[idx[i]], v[idx[i + 1]], v[idx[i + 2]])
		if hit != null:
			var r := from.distance_to(hit)
			if r < reach:
				found = maxf(found, r)
	return found


## Радиус воротника в сторону угла a: спереди и сзади уже, чем по бокам.
func _collar_radius(a: float) -> float:
	return Vector2(0.054 * sin(a), (0.054 if cos(a) > 0.0 else 0.052) * cos(a)).length()


## Всё, что ниже верха воротника, прижимается внутрь него.
func _fit_neck(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var rest: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	for i in v.size():
		var p := v[i]
		if p.y > 1.565:
			continue
		var out := Vector2(p.x, p.z - NECK_MID)
		var angle := atan2(out.x, out.y)
		var room := _collar_radius(angle) - 0.005 - 0.012 * smoothstep(1.50, 1.47, p.y)
		if out.length() > room:
			var k := lerpf(room / out.length(), 1.0, smoothstep(1.548, 1.565, p.y))
			p = Vector3(out.x * k, p.y, NECK_MID + out.y * k)
			v[i] = p
			rest[i * 3] = p.x
			rest[i * 3 + 2] = p.z
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_CUSTOM0] = rest
	return a


## Металлический воротник из трёх колец: закрывает границу кожи и костюма.
func _collar() -> void:
	const N := 48
	var ring := func(y: float, grow: float, lean: float) -> PackedVector3Array:
		var row := PackedVector3Array()
		for i in N + 1:
			var a := TAU * (i % N) / N
			var r := _collar_radius(a) + grow
			# Спереди воротник ниже, под подбородком.
			row.append(Vector3(sin(a) * r, y - lean * maxf(cos(a), 0.0), NECK_MID + cos(a) * r))
		return row
	# Сплошная подложка, чтобы в щелях между кольцами не было видно пустоты.
	sheet([ring.call(1.478, 0.004, 0.0), ring.call(1.512, -0.001, 0.003), ring.call(1.540, -0.003, 0.006)], true, STEEL,
		func(j: int) -> Array: return [["neck_01", 1.0]] if j > 0 else [["neck_01", 0.5], ["spine_03", 0.5]])
	var rings := [[1.482, 1.502, 0.009, 0.0, 0.0], [1.505, 1.522, 0.003, 0.004, 0.5], [1.525, 1.543, 0.001, 0.007, 1.0]]
	for row: Array in rings:
		var low: float = row[0]
		var high: float = row[1]
		var grow: float = row[2]
		var lean: float = row[3]
		var own: float = row[4]
		sheet([ring.call(low, grow - 0.003, lean), ring.call(low + 0.003, grow + 0.002, lean), ring.call(high - 0.003, grow + 0.001, lean), ring.call(high, grow - 0.004, lean)],
			true, COLLAR, func(_j: int) -> Array: return [["neck_01", 0.5 + 0.5 * own], ["spine_03", 0.5 - 0.5 * own]])
	block("neck_01", Vector3(0, 1.507, NECK_MID + _collar_radius(0.0) + 0.006), Vector3(0.012, 0.007, 0.004), Vector3.ZERO, GLOW, 0.0015)


## Расстояние до края пластины в метрах, внутри положительное.
func _plate_depth(p: Vector3) -> float:
	var q := Vector2(rad_to_deg(atan2(-p.x, p.z)) * PER_DEGREE, p.y)
	var best := 1.0
	var poly := PackedVector2Array()
	for c: Vector2 in PLATE_EDGE:
		poly.append(Vector2(c.x * PER_DEGREE, c.y))
	for i in poly.size():
		best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()])))
	if not Geometry2D.is_point_in_polygon(q, poly):
		best = -best
	# Вокруг глаза вырез.
	var eye := Vector2((p.x - EYE_HOLE.x) / 0.0165, (p.y - EYE_HOLE.y) / 0.0090)
	return minf(best, (eye.length() - 1.0) * 0.0090) if p.z > 0.04 else best


## Пластина: кожа нужного участка, мелко нарезанная, обрезанная по краю и приподнятая.
func _face_plate(a: Array) -> void:
	const N := 8
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var cut := [] # треугольники [точка, нормаль, глубина]
	for i in range(0, idx.size(), 3):
		var c := [idx[i], idx[i + 1], idx[i + 2]]
		var mid: Vector3 = (v[c[0]] + v[c[1]] + v[c[2]]) / 3.0
		if _plate_depth(mid) < -0.015 or mid.z < -0.02 or mid.x > 0.0:
			continue
		# Только наружная кожа: глазные яблоки и рот в углу картинки не нужны.
		var out: Vector3 = n[c[0]] + n[c[1]] + n[c[2]]
		if out.normalized().dot(Vector3(mid.x, 0, mid.z).normalized()) < 0.15 or (uv[c[0]].x < 0.36 and uv[c[0]].y > 0.6):
			continue
		var at := func(j: int, k: int) -> Array:
			var w0 := 1.0 - float(j + k) / N
			var p: Vector3 = v[c[0]] * w0 + v[c[1]] * (float(j) / N) + v[c[2]] * (float(k) / N)
			var normal: Vector3 = n[c[0]] * w0 + n[c[1]] * (float(j) / N) + n[c[2]] * (float(k) / N)
			return [p, normal.normalized(), _plate_depth(p)]
		for j in N:
			for k in N - j:
				cut.append([at.call(j, k), at.call(j + 1, k), at.call(j, k + 1)])
				if j + k < N - 1:
					cut.append([at.call(j + 1, k), at.call(j + 1, k + 1), at.call(j, k + 1)])
	var made := []
	for tri: Array in cut:
		var poly := []
		for i in 3:
			var p: Array = tri[i]
			var q: Array = tri[(i + 1) % 3]
			if p[2] >= 0.0:
				poly.append(p)
			if (p[2] >= 0.0) != (q[2] >= 0.0):
				var t: float = p[2] / (p[2] - q[2])
				poly.append([p[0].lerp(q[0], t), p[1].lerp(q[1], t).normalized(), 0.0])
		for i in range(1, poly.size() - 1):
			made.append([poly[0], poly[i], poly[i + 1]])
	# Приподнимаем и считаем нормали уже по выпуклой форме: край ловит свет.
	var normals := {}
	for tri: Array in made:
		var pts := tri.map(func(c: Array) -> Vector3: return c[0] + c[1] * (0.0006 + 0.0026 * smoothstep(0.0, 0.0040, c[2])))
		var face: Vector3 = (pts[2] - pts[0]).cross(pts[1] - pts[0])
		if face.dot(tri[0][1]) < 0.0:
			face = -face
		for i in 3:
			var key: Vector3i = Vector3i((tri[i][0] * 20000.0).round())
			normals[key] = normals.get(key, Vector3.ZERO) + face
			tri[i] = [pts[i], key, tri[i][2]]
	for tri: Array in made:
		for c: Array in tri:
			uv_id = c[2]
			_vertex(c[0], (normals[c[1]] as Vector3).normalized(), Vector2.ZERO, FACE_PLATE, [["Head", 1.0]])
	uv_id = 0.0


## Модуль у виска: шайба с огоньком, накладка и короткая антенна.
func _temple() -> void:
	var a := deg_to_rad(-84.0)
	var y := 1.700
	var from := Vector3(0, y, 0)
	var way := Vector3(sin(a), 0, cos(a))
	var far := 0.0
	for i in range(0, skull[1].size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, skull[0][skull[1][i]], skull[0][skull[1][i + 1]], skull[0][skull[1][i + 2]])
		if hit != null:
			far = maxf(far, from.distance_to(hit))
	var at := from + way * (far + 0.004)
	_disc("Head", at, way, 0.017)
	block("Head", at + Vector3(0.002, 0.017, -0.012), Vector3(0.008, 0.012, 0.040), Vector3(0.45, 0, 0), STEEL, 0.003)
	block("Head", at + Vector3(0.001, 0.030, -0.034), Vector3(0.004, 0.004, 0.038), Vector3(0.75, 0, 0), STEEL, 0.0015)


## От манекена остаются только кисти, у запястья они тоньше.
func _hands(from: Mesh, s: int) -> ArrayMesh:
	var a := from.surface_get_arrays(s)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var keep := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if minf(absf(v[idx[i]].x), minf(absf(v[idx[i + 1]].x), absf(v[idx[i + 2]].x))) > 0.705:
			keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	for i in v.size():
		var p := v[i]
		var k := lerpf(0.80, 0.90, smoothstep(0.73, 0.83, absf(p.x)))
		v[i] = Vector3(p.x, 1.4408 + (p.y - 1.4408) * k, -0.0654 + (p.z + 0.0654) * k)
	a[Mesh.ARRAY_VERTEX] = v
	if keep.size() > 6000: # пальцы манекена слишком подробные
		var lighter := SurfaceTool.new()
		lighter.create_from_arrays(a)
		var less := lighter.generate_lod(1.0, keep.size() / 2)
		if less.size() > 0:
			a[Mesh.ARRAY_INDEX] = less
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


func _vertex(p: Vector3, n: Vector3, uv: Vector2, kind: float, weights: Array) -> void:
	var bones := PackedInt32Array([0, 0, 0, 0])
	var parts := PackedFloat32Array([0, 0, 0, 0])
	var list := weights.duplicate()
	if list.size() > 4:
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var total := 0.0
	for i in mini(list.size(), 4):
		total += list[i][1]
	for i in mini(list.size(), 4):
		bones[i] = _bind(list[i][0])
		parts[i] = list[i][1] / total
	st.set_normal(n)
	st.set_uv(uv * uv_size)
	st.set_uv2(Vector2(kind, uv_id))
	st.set_custom(0, Color(p.x, p.y, p.z))
	st.set_bones(bones)
	st.set_weights(parts)
	# Верх туловища чуть опущен. Шейдер рисует по неопущенной точке.
	st.add_vertex(p + Vector3.DOWN * neck_cut * smoothstep(1.50, 1.60, p.y))


## Вылепленная сетка: веса костей берутся по месту каждой вершины.
func _sculpt(field: RefCounted, lo: Vector3, hi: Vector3, cell: float, triangles: int, kind: float, weights: Callable) -> void:
	var made: Array = field.build(lo, hi, cell, triangles)
	var v: PackedVector3Array = made[0]
	var n: PackedVector3Array = made[1]
	var cache := {}
	for i: int in made[2]:
		if not cache.has(i):
			cache[i] = weights.call(v[i])
		_vertex(v[i], n[i], Vector2.ZERO, kind, cache[i])


## Труба с развёрткой в метрах.
func cloth(base: Vector3, along: Vector3, front: Vector3, rings: Array, from: float, to: float, weights: Callable, kind: float,
		nx: int, ny: int, folds := 0.0) -> void:
	tube(base, along, front, rings, from, to, weights, kind, nx, ny, folds)


func _spine(y: float) -> Array:
	return _chain([["pelvis", 0.0], ["spine_01", 1.05], ["spine_02", 1.17], ["spine_03", 1.30]], y, 0.05)


# --- Туловище и руки одним куском: от шеи через трапецию в плечо без стыков ---

func _torso() -> void:
	var f := Sdf.new()
	f.floor_y = 0.845
	f.roof_y = 1.535
	f.wide = 0.722
	f.custom(func(p: Vector3) -> float:
		var v := Vector2(p.x, p.z - MID.z)
		var y := clampf(p.y, 0.845, 1.51)
		return maxf((v.length() - _oval(BODY, y, atan2(v.x, v.y))) * 0.9, p.y - 1.51))
	const add := 0.0025
	for x: float in [1.0, -1.0]:
		# Трапеция и дельта.
		f.stick(Vector3(x * 0.022, 1.522, -0.022), Vector3(x * 0.150, 1.458, -0.045), 0.031, 0.030 + add, 0.042)
		f.stick(Vector3(x * 0.140, 1.438, -0.048), Vector3(x * 0.215, 1.437, -0.066), 0.044 + add, 0.041 + add, 0.034)
		var row := [[0.215, 0.041], [0.30, 0.034], [0.42, 0.030], [0.466, 0.031], [0.52, 0.035], [0.62, 0.028], [0.72, 0.022]]
		for i in row.size() - 1:
			f.stick(Vector3(x * row[i][0], 1.4408, -0.066), Vector3(x * row[i + 1][0], 1.4408, -0.066), row[i][1] + add, row[i + 1][1] + add, 0.012)
	_sculpt(f, Vector3(-0.73, 0.835, -0.16), Vector3(0.73, 1.545, 0.13), 0.0075, 11500, SUIT, _body_weights)


func _body_weights(p: Vector3) -> Array:
	var u := absf(p.x)
	var s := "l" if p.x > 0.0 else "r"
	var gate := maxf(smoothstep(1.31, 1.40, p.y), smoothstep(0.17, 0.23, u)) * smoothstep(0.07, 0.19, u)
	var out := {}
	if gate < 1.0:
		for w: Array in _spine(p.y):
			out[w[0]] = w[1] * (1.0 - gate)
	if gate > 0.0:
		for w: Array in _chain([["spine_03", 0.0], ["clavicle_" + s, -0.072], ["upperarm_" + s, 0.0], ["lowerarm_" + s, 0.274]], u - 0.1919, 0.075):
			out[w[0]] = out.get(w[0], 0.0) + w[1] * gate
	return out.keys().map(func(b: String) -> Array: return [b, out[b]]).filter(func(w: Array) -> bool: return w[1] > 0.001)


func _legs() -> void:
	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var hip := _rest("thigh_" + s)
		var down := (_rest("foot_" + s) - hip).normalized()
		var rings := [[-0.05, 0.052, 0.062, 0.078], [0.03, 0.075, 0.078, 0.090], [0.15, 0.068, 0.070, 0.073], [0.30, 0.052, 0.055, 0.055], [0.40, 0.045, 0.051, 0.047],
			[0.47, 0.045, 0.046, 0.055], [0.55, 0.048, 0.045, 0.063], [0.66, 0.037, 0.037, 0.045], [0.76, 0.029, 0.031, 0.032], [0.83, 0.029, 0.031, 0.031]]
		rings = rings.map(func(r: Array) -> Array:
			var add := 0.0035 if r[0] < 0.7 else 0.0 # у щиколотки не толще
			return [r[0], r[1] + add, r[2] + add, r[3] + add])
		tube(hip, down, Vector3.BACK, rings, -0.05, 0.82,
			func(t: float) -> Array: return _chain([["pelvis", 0.0], ["thigh_" + s, -0.01], ["calf_" + s, 0.40], ["foot_" + s, 0.83]], t, 0.045),
			SUIT, 24, 40)


# --- Киборг ---

## Суставы, накладные панели и ботинки. Швы и светящиеся линии рисует шейдер.
func _kiborg() -> void:
	var all := Vector2(-180, 180)
	var up := Vector3.UP
	var fwd := Vector3.BACK
	# Круг с огоньком на груди и позвонки на спине.
	_disc("spine_03", Vector3(0, 1.385, MID.z + _section(BODY, 1.385).y + 0.002), Vector3.BACK, 0.022)
	for i in 6:
		var y := 1.06 + i * 0.062
		block(_spine(y)[-1][0], Vector3(0, y, MID.z - _section(BODY, y).z - 0.004), Vector3(0.030, 0.042, 0.014), Vector3.ZERO, STEEL, 0.005)
		block(_spine(y)[-1][0], Vector3(0, y, MID.z - _section(BODY, y).z - 0.012), Vector3(0.010, 0.022, 0.004), Vector3.ZERO, GLOW, 0.0015)
	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var out := Vector3(x, 0, 0)
		var arm := _rest("upperarm_" + s)
		var elbow := _rest("lowerarm_" + s)
		var wrist := _rest("hand_" + s)
		# Щиток предплечья и локоть.
		shell("lowerarm_" + s, [], elbow, out, up, round_rings([[0.055, 0.041], [0.09, 0.046], [0.17, 0.038], [0.235, 0.032]]), 0.06, 0.232, Vector2(-125, 125), PLATE, 28, 14)
		shell("lowerarm_" + s, [], elbow, out, up, round_rings([[-0.03, 0.036], [0.0, 0.038], [0.03, 0.037]]), -0.028, 0.028, all, STEEL, 28, 8)
		_disc("lowerarm_" + s, elbow + Vector3(0, 0, -0.038), Vector3.FORWARD, 0.019)
		_disc("lowerarm_" + s, elbow + Vector3(0, 0.038, 0), Vector3.UP, 0.016)
		shell("hand_" + s, [], wrist, out, up, round_rings([[-0.032, 0.029], [0.0, 0.031], [0.006, 0.029]]), -0.03, 0.005, all, STEEL, 24, 4)

		var hip := _rest("thigh_" + s)
		var knee := _rest("calf_" + s)
		var ankle := _rest("foot_" + s)
		var down := (ankle - knee).normalized()
		shell("thigh_" + s, [], hip, (knee - hip).normalized(), fwd, [[0.09, 0.081, 0.084, 0.085], [0.18, 0.070, 0.074, 0.074], [0.30, 0.056, 0.060, 0.058]], 0.10, 0.29, _order(x * 38.0, x * 142.0), PLATE, 24, 14)
		shell("calf_" + s, [], knee, down, fwd, round_rings([[-0.045, 0.049], [0.0, 0.052], [0.045, 0.048]]), -0.042, 0.042, all, STEEL, 32, 10)
		shell("calf_" + s, [], knee, down, fwd, [[-0.05, 0.030, 0.058, 0.05], [0.0, 0.042, 0.068, 0.05], [0.05, 0.030, 0.058, 0.05]], -0.048, 0.048, Vector2(-44, 44), PLATE, 16, 12)
		_disc("calf_" + s, knee + Vector3(x * 0.052, 0, 0), out, 0.023)
		shell("calf_" + s, [], knee, down, fwd, [[0.06, 0.049, 0.054, 0.060], [0.14, 0.052, 0.054, 0.068], [0.26, 0.040, 0.045, 0.050], [0.37, 0.033, 0.040, 0.040]], 0.07, 0.36, Vector2(-70, 70), PLATE, 24, 18)
		# Ботинок-протез: щиколотка, ступня, носок, платформа.
		shell("calf_" + s, [], ankle, up, fwd, round_rings([[-0.02, 0.037], [0.04, 0.035], [0.10, 0.036]]), -0.02, 0.10, all, PLATE, 32, 6)
		_disc("foot_" + s, ankle + Vector3(x * 0.038, 0, 0), out, 0.018)
		var sole := Vector3(ankle.x, 0.020, ankle.z)
		shell("foot_" + s, [], sole, fwd, up, [[-0.078, 0.004, 0.012, 0.010], [-0.066, 0.028, 0.048, 0.012], [-0.02, 0.043, 0.095, 0.012], [0.04, 0.045, 0.086, 0.012], [0.10, 0.048, 0.058, 0.012], [0.155, 0.047, 0.046, 0.012]],
			-0.078, 0.152, Vector2(-92, 92), SUIT, 24, 16)
		shell("ball_" + s, [], sole, fwd, up, [[0.14, 0.047, 0.048, 0.012], [0.20, 0.043, 0.042, 0.012], [0.24, 0.030, 0.028, 0.012], [0.258, 0.006, 0.010, 0.008]],
			0.146, 0.258, Vector2(-92, 92), PLATE, 24, 10)
		block("foot_" + s, sole + Vector3(0, -0.006, 0.040), Vector3(0.082, 0.020, 0.205), Vector3.ZERO, STEEL, 0.007)
		block("ball_" + s, sole + Vector3(0, -0.006, 0.190), Vector3(0.066, 0.020, 0.100), Vector3.ZERO, STEEL, 0.009)


## Шайба сустава: стальной бортик и огонёк в середине. face: куда смотрит.
func _disc(bone: String, at: Vector3, face: Vector3, radius: float) -> void:
	var basis := Basis(Quaternion(Vector3.UP, face))
	for row: Array in [[radius, 0.014, STEEL, 0.0], [radius * 0.62, 0.006, PLATE, 0.0085], [radius * 0.34, 0.004, GLOW, 0.0112]]:
		var disc := CylinderMesh.new()
		disc.top_radius = row[0] * 0.88
		disc.bottom_radius = row[0]
		disc.height = row[1]
		disc.radial_segments = 24
		disc.rings = 1
		add_mesh(disc, Transform3D(basis, at + face * float(row[3])), bone, row[2])


## Панели мельче, чем у Оптимуса и спецназовца: столько граней им не нужно.
func shell(bone: String, over: Array, base: Vector3, along: Vector3, front: Vector3, rings: Array, from: float, to: float,
		arc: Vector2, kind := PLATE, nx := 24, ny := 10, lift := 0.0) -> void:
	super(bone, over, base, along, front, rings, from, to, arc, kind, maxi(nx * 2 / 3, 3), maxi(ny * 2 / 3, 2), lift)
