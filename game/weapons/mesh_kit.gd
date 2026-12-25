extends RefCounted
## Детали из профилей. Профиль задаётся сбоку в миллиметрах:
## u вперёд (к дулу), v вверх. Толщина w идёт вправо. В сцене это (w, v, -u).

const MM := 0.001
const ROUND := 3


static func to3(u: float, v: float, w: float) -> Vector3:
	return Vector3(w, v, -u) * MM


## Выдавливает профиль на толщину width и снимает фаску bevel по краям.
static func extrude(profile: Array, width: float, bevel: float, center_w := 0.0) -> ArrayMesh:
	var pts := PackedVector2Array(profile)
	var area := 0.0
	for i in pts.size():
		area += pts[i].cross(pts[(i + 1) % pts.size()])
	if area < 0.0:
		pts.reverse()
	var n := pts.size()
	var inner := PackedVector2Array()
	for i in n:
		var a := (pts[i] - pts[(i + n - 1) % n]).normalized()
		var b := (pts[(i + 1) % n] - pts[i]).normalized()
		var na := Vector2(-a.y, a.x)
		var nb := Vector2(-b.y, b.x)
		inner.append(pts[i] + (na + nb) / maxf(1.0 + na.dot(nb), 0.35) * bevel)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := width * 0.5
	# Нормаль каждой стороны; пологие углы сглаживаются, острые остаются рёбрами.
	var sides := PackedVector2Array()
	for i in n:
		var e := (pts[(i + 1) % n] - pts[i]).normalized()
		sides.append(Vector2(e.y, -e.x))
	# Кромка скруглена четвертью окружности: ловит блик, как настоящий металл.
	var rings := []
	for k in ROUND + 1:
		rings.append(PI * 0.5 * k / ROUND)
	var steps := []
	for a: float in rings:
		steps.append([-half + bevel - bevel * cos(a), sin(a), -cos(a)])
	for k in range(ROUND, -1, -1):
		steps.append([half - bevel + bevel * cos(rings[k]), sin(rings[k]), cos(rings[k])])
	for layer in steps.size() - 1:
		var flat := layer == ROUND
		for i in n:
			var j := (i + 1) % n
			var q: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for c: Array in [[i, layer], [j, layer], [j, layer + 1], [i, layer + 1]]:
				var step: Array = steps[c[1]]
				var p := inner[c[0]].lerp(pts[c[0]], step[1])
				q.append(to3(p.x, p.y, center_w + step[0]))
				var other := sides[(i + n - 1) % n] if c[0] == i else sides[j]
				var s2 := (sides[i] + other).normalized() if sides[i].dot(other) > 0.75 else sides[i]
				ns.append(Vector3(step[2], s2.y * step[1], -s2.x * step[1]).normalized())
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				_tri_smooth(st, q, ns, t, 0.0 if flat else 1.0)
	var tris := Geometry2D.triangulate_polygon(inner)
	if tris.is_empty(): # на крутых изгибах внутренний контур пересекает сам себя: режем по внешнему
		tris = Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		push_error("деталь без боковых стенок: контур пересекает сам себя")
	for side: float in [-1.0, 1.0]:
		for i in range(0, tris.size(), 3):
			var q: Array[Vector3] = []
			for k in 3:
				var p := inner[tris[i + k]]
				q.append(to3(p.x, p.y, center_w + half * side))
			_tri(st, q[0], q[1], q[2], Vector3(side, 0, 0))
	return st.commit()


## Полоса постоянной толщины вдоль ломаной: скоба, курок, рычажки.
static func ribbon(path: Array, thick: float, width: float, bevel: float, center_w := 0.0) -> ArrayMesh:
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	for i in path.size():
		var a: Vector2 = path[maxi(i - 1, 0)]
		var b: Vector2 = path[mini(i + 1, path.size() - 1)]
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x) * thick * 0.5
		left.append(path[i] + side)
		right.append(path[i] - side)
	right.reverse()
	return extrude(left + right, width, bevel, center_w)


## Плавная кривая через точки (Catmull-Rom): скобы и рычаги без изломов.
static func curve(path: Array, parts := 5) -> Array:
	var out := []
	for i in path.size() - 1:
		var a: Vector2 = path[maxi(i - 1, 0)]
		var d: Vector2 = path[mini(i + 2, path.size() - 1)]
		for k in parts:
			out.append((path[i] as Vector2).cubic_interpolate(path[i + 1], a, d, float(k) / parts))
	out.append(path[-1])
	return out


## Вершинный цвет r: насколько это кромка, там шейдер стирает воронение.
static func _tri_smooth(st: SurfaceTool, q: Array[Vector3], ns: Array[Vector3], t: Array, edge: float) -> void:
	var face := (q[t[2]] - q[t[0]]).cross(q[t[1]] - q[t[0]])
	if face.length_squared() < 1e-20:
		return
	if face.dot(ns[t[0]] + ns[t[1]] + ns[t[2]]) < 0.0:
		t = [t[0], t[2], t[1]]
	for i: int in t:
		st.set_color(Color(edge, 0, 0))
		st.set_normal(ns[i])
		st.add_vertex(q[i])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-20:
		return
	n = n.normalized()
	if n.dot(hint) < 0.0:
		n = -n
		var t := b
		b = c
		c = t
	for p: Vector3 in [a, b, c]:
		st.set_color(Color.BLACK)
		st.set_normal(n)
		st.add_vertex(p)
