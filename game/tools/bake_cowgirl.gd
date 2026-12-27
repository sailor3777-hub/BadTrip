extends "res://tools/rocketbox.gd"
## Ковбойша: готовая женщина из Microsoft Rocketbox (MIT) на нашем скелете, плюс клетка на рубашке, шляпа, пряжка и сапоги.
## Запуск: godot --headless --path game -s res://tools/bake_cowgirl.gd
## Исходники (в git их нет): art_source/rocketbox/Female_Adult_01. Результат: res://enemies/model/cowgirl.scn
## Поверхности: 0 тело, 1 голова, 2 волосы и ресницы, 3 шляпа, пряжка и сапоги.

const SHADER := "res://enemies/cowgirl_skin.gdshader"
# Вид поверхности в снаряжении (UV2.x), те же числа в cowgirl_skin.gdshader.
const HIDE := 5.0 # кожа сапог
const STEEL := 8.0 # латунь
const HAT := 9.0 # фетр и подошвы
const HAT_MID := Vector3(0, -0.045, -0.050) # y: насколько тулья ниже, чем у прежней вылепленной головы

var front_mesh: PackedVector3Array # вершины тела после переноса: по ним садится пряжка


func _initialize() -> void:
	var root := _open()
	var view: MeshInstance3D = sk.get_node("Body")
	var source := _source("Female_Adult_01", "f001")
	var scene: Node = source[0]
	var model: MeshInstance3D = source[1]

	var mesh := ArrayMesh.new()
	for s in 3:
		_move_surface(model, s, mesh)
	front_mesh = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	_hat()
	_belt()
	_boots()
	st.index()
	st.generate_tangents()
	st.commit(mesh)
	_materials(mesh)
	var total := 0
	for s in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(s) / 3
		mesh.surface_set_name(s, ["body", "head", "hair", "gear"][s])
	view.mesh = mesh
	root.name = "Cowgirl"
	var packed := PackedScene.new()
	packed.pack(root)
	print("треугольников ", total, " сохранено: ", ResourceSaver.save(packed, "res://enemies/model/cowgirl.scn", ResourceSaver.FLAG_COMPRESS))
	root.free()
	scene.free()
	quit()


## Туфли не нужны, вместо них сапоги.
func _drop(s: int, p: Vector3) -> bool:
	return s == 0 and p.y < 0.11


## Ничего не должно торчать сквозь голенище и тулью: такие точки прижимаются внутрь.
func _tuck(s: int, p: Vector3) -> Vector3:
	if s == 0 and p.y < 0.40:
		var side := "l" if p.x > 0.0 else "r"
		var ankle := _rest("foot_" + side)
		var shin := (_rest("calf_" + side) - ankle).normalized()
		var t := (p - ankle).dot(shin)
		var out := p - ankle - shin * t
		var room := _oval(_shaft(), t, atan2(out.x, out.z)) - 0.006
		if t < 0.30 and out.length() > room:
			p -= out.normalized() * (out.length() - room)
	if s > 0:
		# Хвост завязан на уровне полей: вместе с резинкой опускаем его под шляпу.
		p.y -= 0.045 * (float(p.z < -0.12) if s == 2 else smoothstep(-0.140, -0.165, p.z) * smoothstep(1.66, 1.69, p.y))
		# Резинка хвоста торчала клином: укорочена, хвост за ней придвинут к затылку.
		if p.z < -0.150:
			p.z = -0.150 + (p.z + 0.150) * 0.3 if p.z > -0.185 else p.z + 0.0245
		var brim := 1.772 + HAT_MID.y
		if p.y > brim:
			var y := minf(p.y - HAT_MID.y, 1.896)
			var wide := remap(y, 1.772, 1.897, 0.089, 0.068)
			var flat := Vector2(p.x - HAT_MID.x, p.z - HAT_MID.z)
			var deep := remap(y, 1.772, 1.897, 0.106 if flat.y > 0.0 else 0.108, 0.078 if flat.y > 0.0 else 0.079)
			var r := pow(pow(absf(flat.x) / wide, 2.1) + pow(absf(flat.y) / deep, 2.1), 1.0 / 2.1)
			if r > 1.0:
				flat = flat.lerp(flat / r, smoothstep(brim, brim + 0.012, p.y))
			p = Vector3(HAT_MID.x + flat.x, minf(p.y, 1.878 + HAT_MID.y), HAT_MID.z + flat.y)
	return p


# --- Снаряжение ---

## Голенище: [высота по кости голени, полуширина, вперёд, назад].
func _shaft() -> Array:
	return [[-0.02, 0.042, 0.050, 0.052], [0.05, 0.040, 0.043, 0.049], [0.14, 0.049, 0.050, 0.063], [0.24, 0.060, 0.059, 0.077], [0.31, 0.062, 0.061, 0.079]]


## Ковбойская шляпа: тулья с заломом и поля, загнутые по бокам.
func _hat() -> void:
	const N := 48
	var head := func(_j: int) -> Array: return [["Head", 1.0]]
	var oval := func(a: float, wide: float, front: float, back: float) -> Vector2:
		var deep := front if cos(a) > 0.0 else back
		var r := pow(pow(absf(cos(a)) / deep, 2.1) + pow(absf(sin(a)) / wide, 2.1), -1.0 / 2.1)
		return Vector2(sin(a) * r, cos(a) * r)
	var crown := []
	for row: Array in [[1.772, 0.093, 0.110, 0.112], [1.800, 0.091, 0.107, 0.109], [1.840, 0.087, 0.101, 0.102], [1.875, 0.081, 0.092, 0.093],
			[1.897, 0.072, 0.082, 0.083], [1.908, 0.056, 0.065, 0.066], [1.908, 0.032, 0.038, 0.038], [1.906, 0.001, 0.001, 0.001]]:
		var ring := PackedVector3Array()
		for i in N + 1:
			var p: Vector2 = oval.call(TAU * (i % N) / N, row[1], row[2], row[3])
			var dent := 0.022 * exp(-pow(p.x / 0.024, 2.0)) * smoothstep(1.85, 1.905, row[0]) # залом вдоль тульи
			ring.append(HAT_MID + Vector3(p.x, row[0] - dent, p.y))
		crown.append(ring)
	sheet(crown, true, HAT, head)
	var brim := func(a: float, k: float, lift: float) -> Vector3:
		var inner: Vector2 = oval.call(a, 0.092, 0.109, 0.111)
		var outer: Vector2 = oval.call(a, 0.168, 0.190, 0.184)
		var p := inner.lerp(outer, k)
		var y := 1.775 + pow(k, 2.0) * (0.062 * pow(absf(sin(a)), 3.0) + 0.016 * maxf(cos(a), 0.0) - 0.006) + lift
		return HAT_MID + Vector3(p.x, y, p.y)
	for layer: Array in [[0.0045, false], [-0.0045, true]]:
		var rows := []
		for j in 7:
			var row := PackedVector3Array()
			for i in N + 1:
				row.append(brim.call(TAU * (i % N) / N, j / 6.0, layer[0]))
			rows.append(row)
		sheet(rows, true, HAT, head, false, false, Vector3.DOWN if layer[1] else Vector3.UP)
	var rim := []
	for j in 7:
		var row := PackedVector3Array()
		for i in N + 1:
			var a := TAU * (i % N) / N
			var p: Vector3 = brim.call(a, 1.0, 0.0)
			row.append(p + (Vector3(sin(a), 0, cos(a)) * cos(TAU * j / 6.0) + Vector3.UP * sin(TAU * j / 6.0)) * 0.0056)
		rim.append(row)
	sheet(rim, true, HAT, head, false, true)
	var band := [] # лента с заклёпкой
	for y: float in [1.778, 1.788, 1.798, 1.808]:
		var lift := 0.004 if y > 1.779 and y < 1.807 else 0.0
		var ring := PackedVector3Array()
		for i in N + 1:
			var p: Vector2 = oval.call(TAU * (i % N) / N, 0.092 + lift, 0.109 + lift, 0.111 + lift)
			ring.append(HAT_MID + Vector3(p.x, y, p.y))
		band.append(ring)
	sheet(band, true, HIDE, head)
	block("Head", HAT_MID + Vector3(0, 1.793, 0.117), Vector3(0.020, 0.020, 0.006), Vector3(0, 0, PI / 4), STEEL, 0.002)


## Ремень поверх рубашки: обнимает тело там, где оно на самом деле.
func _belt() -> void:
	const N := 48
	const Y := 0.99
	var mid := Vector3(0, 0, -0.01)
	var reach := PackedFloat32Array()
	reach.resize(N)
	for p in front_mesh:
		if absf(p.x) < 0.25 and absf(p.y - Y) < 0.04:
			var i := posmod(roundi(atan2(p.x, p.z - mid.z) / TAU * N), N)
			reach[i] = maxf(reach[i], Vector2(p.x, p.z - mid.z).length())
	for pass_ in 2: # дыры между вершинами заполняют соседи
		var was := reach.duplicate()
		for i in N:
			reach[i] = maxf(was[i], (was[posmod(i - 1, N)] + was[(i + 1) % N]) * 0.5)
	var at := func(i: int, y: float, lift: float) -> Vector3:
		var a := TAU * i / N
		var r := (reach[posmod(i - 1, N)] + reach[posmod(i, N)] * 2.0 + reach[(i + 1) % N]) * 0.25 + lift
		return mid + Vector3(sin(a) * r, y, cos(a) * r)
	var rows := []
	for edge: Array in [[-0.024, 0.0], [-0.018, 0.009], [0.018, 0.009], [0.024, 0.0]]:
		var row := PackedVector3Array()
		for i in N + 1:
			row.append(at.call(i % N, Y + edge[0], edge[1]))
		rows.append(row)
	sheet(rows, true, HIDE, func(_j: int) -> Array: return [["pelvis", 0.6], ["spine_01", 0.4]])
	var z: float = at.call(0, Y, 0.009).z
	block("pelvis", Vector3(0, Y, z + 0.004), Vector3(0.064, 0.048, 0.010), Vector3.ZERO, STEEL, 0.008)
	block("pelvis", Vector3(0, Y, z + 0.010), Vector3(0.036, 0.024, 0.006), Vector3.ZERO, HIDE, 0.003)


## Сапоги: голенище поверх джинсов, ступня с острым носом, каблук и подошва.
func _boots() -> void:
	var up := Vector3.UP
	var fwd := Vector3.BACK
	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var ankle := _rest("foot_" + s)
		var shin := (_rest("calf_" + s) - ankle).normalized() # голенище идёт по кости, иначе джинсы лезут наружу
		var calf := func(_t: float) -> Array: return [["calf_" + s, 1.0]]
		tube(ankle, shin, fwd, _shaft(), -0.02, 0.30, calf, HIDE, 32, 14)
		tube(ankle, shin, fwd, [[0.28, 0.066, 0.065, 0.083], [0.31, 0.067, 0.066, 0.084]], 0.288, 0.308, calf, HAT, 32, 2)
		var sole := Vector3(ankle.x, 0.026, ankle.z)
		var foot := func(_t: float) -> Array: return [["foot_" + s, 1.0]]
		var ball := func(_t: float) -> Array: return [["ball_" + s, 1.0]]
		_vamp(sole, [[-0.084, 0.004, 0.012, 0.010], [-0.072, 0.028, 0.046, 0.012], [-0.02, 0.043, 0.092, 0.012], [0.04, 0.045, 0.084, 0.012], [0.10, 0.047, 0.056, 0.012], [0.155, 0.045, 0.042, 0.012]], -0.084, 0.152, foot, 16)
		_vamp(sole, [[0.14, 0.046, 0.044, 0.012], [0.19, 0.037, 0.036, 0.012], [0.232, 0.022, 0.026, 0.012], [0.256, 0.004, 0.012, 0.006]], 0.145, 0.256, ball, 10)
		block("foot_" + s, Vector3(ankle.x, 0.022, ankle.z - 0.035), Vector3(0.064, 0.044, 0.060), Vector3.ZERO, HAT, 0.008)
		block("foot_" + s, sole + Vector3(0, -0.006, 0.095), Vector3(0.082, 0.016, 0.110), Vector3.ZERO, HAT, 0.006)
		block("ball_" + s, sole + Vector3(0, -0.006, 0.187), Vector3(0.058, 0.016, 0.085), Vector3.ZERO, HAT, 0.008)


## Верх ступни: труба, замкнутая по кругу.
func _vamp(base: Vector3, rings: Array, from: float, to: float, weights: Callable, ny: int) -> void:
	tube(base, Vector3.BACK, Vector3.UP, rings, from, to, weights, HIDE, 24, ny)


# --- Картинки ---

func _materials(mesh: ArrayMesh) -> void:
	var shader: Shader = load(SHADER)
	var shirt: Image = _tga("body_color", 2048)
	_plaid(shirt)
	shirt.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	var sets := [
		[_texture(shirt), _texture(_tga("body_normal", 1024), true), _texture(_tga("body_specular", 512))],
		[_texture(_tga("head_color", 2048)), _texture(_tga("head_normal", 1024), true), _texture(_tga("head_specular", 512))],
		[_texture(_tga("opacity_color", 1024)), null, null],
		[null, null, null],
	]
	for s in 4:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("part", s)
		for i in 3:
			if sets[s][i]:
				m.set_shader_parameter(["albedo_tex", "normal_tex", "spec_tex"][i], sets[s][i])
		mesh.surface_set_material(s, m)


## Розовую ткань перекрашивает в красно-синюю клетку, складки и швы остаются от исходника.
func _plaid(img: Image) -> void:
	const CELL := 98.0 # шаг клетки в точках карты 2048
	var red := Vector3(0.55, 0.14, 0.12)
	var dark := Vector3(0.32, 0.08, 0.13)
	var navy := Vector3(0.09, 0.10, 0.19)
	var cream := Vector3(0.74, 0.66, 0.54)
	var data := img.get_data()
	var w := img.get_width()
	for y in img.get_height():
		for x in w:
			var i := (y * w + x) * 4
			var r := data[i] / 255.0
			var g := data[i + 1] / 255.0
			var b := data[i + 2] / 255.0
			var pink := smoothstep(0.045, 0.085, r - g) * smoothstep(-0.012, 0.008, b - g)
			# Кисти в углах карты не трогаем: ногти там тоже розоватые.
			if pink <= 0.0 or (y < 560 and (x < 640 or x > 1400)):
				continue
			var u := fposmod(x / CELL, 1.0)
			var v := fposmod(y / CELL, 1.0)
			var wide_u := u < 0.42
			var wide_v := v < 0.42
			var c := dark if wide_u else red
			if wide_v:
				c = navy if wide_u else dark
			if (u > 0.68 and u < 0.74) or (v > 0.68 and v < 0.74):
				c = c.lerp(cream, 0.7)
			var lum := r * 0.3 + g * 0.6 + b * 0.1
			c *= pow(lum / 0.47, 1.1) * (0.96 + 0.08 * float((x + y) % 4 < 2)) # саржевое плетение
			data[i] = int(clampf(lerpf(r, c.x, pink), 0.0, 1.0) * 255.0)
			data[i + 1] = int(clampf(lerpf(g, c.y, pink), 0.0, 1.0) * 255.0)
			data[i + 2] = int(clampf(lerpf(b, c.z, pink), 0.0, 1.0) * 255.0)
	img.set_data(w, img.get_height(), false, Image.FORMAT_RGBA8, data)
