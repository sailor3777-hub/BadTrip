extends RefCounted
## Лепка для скриптов сборки моделей: фигура задаётся мягким объединением простых объёмов (поле расстояний),
## по полю строится гладкая сетка (surface nets) и прореживается до нужного числа треугольников.

var prims := [] # по порядку: [вид, мягкость, вычитать, параметры...]
var floor_y := -100.0 # ниже и выше фигура срезана
var roof_y := 100.0
var wide := 100.0 # дальше от середины по x тоже


## Капсула с разными радиусами на концах.
func stick(a: Vector3, b: Vector3, ra: float, rb: float, k := 0.008, cut := false) -> void:
	prims.append([1, k, cut, a, b, ra, rb])


## Своя функция расстояния: туловище по сечениям.
func custom(f: Callable, k := 0.008, cut := false) -> void:
	prims.append([2, k, cut, f])


func at(p: Vector3) -> float:
	var d := 1.0
	for q: Array in prims:
		var e: float
		match q[0]:
			1:
				var a: Vector3 = q[3]
				var ab: Vector3 = q[4] - a
				var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				e = p.distance_to(a + ab * t) - lerpf(q[5], q[6], t)
			_:
				e = q[3].call(p)
		var k: float = q[1]
		if q[2]: # вырезать
			var h := clampf(0.5 - 0.5 * (d + e) / k, 0.0, 1.0)
			d = lerpf(d, -e, h) + k * h * (1.0 - h)
		else:
			var h := clampf(0.5 + 0.5 * (e - d) / k, 0.0, 1.0)
			d = lerpf(e, d, h) - k * h * (1.0 - h)
	return maxf(d, maxf(maxf(floor_y - p.y, p.y - roof_y), absf(p.x) - wide))


func normal(p: Vector3, e := 0.001) -> Vector3:
	return Vector3(at(p + Vector3(e, 0, 0)) - at(p - Vector3(e, 0, 0)), at(p + Vector3(0, e, 0)) - at(p - Vector3(0, e, 0)),
		at(p + Vector3(0, 0, e)) - at(p - Vector3(0, 0, e))).normalized()


## Сетка в коробке lo..hi с шагом cell, не больше triangles треугольников: [вершины, нормали, номера].
func build(lo: Vector3, hi: Vector3, cell: float, triangles: int) -> Array:
	var n := Vector3i(((hi - lo) / cell).ceil())
	var sx := n.x + 1
	var sy := n.y + 1
	var sz := n.z + 1
	var val := PackedFloat32Array()
	val.resize(sx * sy * sz)
	val.fill(INF)
	# Сначала крупными кубиками: далеко от поверхности каждую точку считать незачем.
	const B := 4
	var far := []
	for bz in range(0, n.z, B):
		for by in range(0, n.y, B):
			for bx in range(0, n.x, B):
				var c := at(lo + Vector3(bx + B * 0.5, by + B * 0.5, bz + B * 0.5) * cell)
				if absf(c) > cell * B * 1.3:
					far.append([bx, by, bz, c])
					continue
				for z in range(bz, mini(bz + B + 1, sz)):
					for y in range(by, mini(by + B + 1, sy)):
						for x in range(bx, mini(bx + B + 1, sx)):
							var i := x + sx * (y + sy * z)
							if val[i] == INF:
								val[i] = at(lo + Vector3(x, y, z) * cell)
	for q: Array in far:
		for z in range(q[2], mini(q[2] + B + 1, sz)):
			for y in range(q[1], mini(q[1] + B + 1, sy)):
				for x in range(q[0], mini(q[0] + B + 1, sx)):
					var i := x + sx * (y + sy * z)
					if val[i] == INF:
						val[i] = q[3]
	var verts := PackedVector3Array()
	var cells := {}
	var step := [1, sx, sx * sy]
	for z in n.z:
		for y in n.y:
			for x in n.x:
				var base := x + sx * (y + sy * z)
				var inside := 0
				for c in 8:
					if val[base + (c & 1) + (c >> 1 & 1) * sx + (c >> 2) * sx * sy] < 0.0:
						inside += 1
				if inside == 0 or inside == 8:
					continue
				var sum := Vector3.ZERO
				var count := 0
				for axis in 3:
					for c in 8:
						if c & (1 << axis):
							continue
						var i: int = base + (c & 1) + (c >> 1 & 1) * sx + (c >> 2) * sx * sy
						var a := val[i]
						var b: float = val[i + step[axis]]
						if (a < 0.0) != (b < 0.0):
							var p := Vector3(c & 1, c >> 1 & 1, c >> 2)
							p[axis] = a / (a - b)
							sum += p
							count += 1
				cells[base] = verts.size()
				verts.append(lo + (Vector3(x, y, z) + sum / count) * cell)
	var normals := PackedVector3Array()
	for p in verts:
		normals.append(normal(p, cell * 0.5))
	var index := PackedInt32Array()
	for z in range(1, n.z):
		for y in range(1, n.y):
			for x in range(1, n.x):
				var i := x + sx * (y + sy * z)
				for axis in 3:
					if (val[i] < 0.0) == (val[i + step[axis]] < 0.0):
						continue
					var u: int = step[(axis + 1) % 3]
					var w: int = step[(axis + 2) % 3]
					var q := [cells.get(i - u - w, -1), cells.get(i - w, -1), cells.get(i, -1), cells.get(i - u, -1)]
					if -1 in q:
						continue
					for tri: Array in [[0, 1, 2], [0, 2, 3]]:
						var a: int = q[tri[0]]
						var b: int = q[tri[1]]
						var c: int = q[tri[2]]
						if (verts[c] - verts[a]).cross(verts[b] - verts[a]).dot(normals[a] + normals[b] + normals[c]) < 0.0:
							index.append_array([a, c, b])
						else:
							index.append_array([a, b, c])
	if index.size() > triangles * 3:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = index
		var st := SurfaceTool.new()
		st.create_from_arrays(arrays)
		var less := st.generate_lod(1.0, triangles * 3)
		if less.size() > 0:
			index = less
	return [verts, normals, index]
