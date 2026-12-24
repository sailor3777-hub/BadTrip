extends RefCounted
## Детали из профилей. Профиль задаётся сбоку в миллиметрах:
## u вперёд (к дулу), v вверх. Толщина w идёт вправо. В сцене это (w, v, -u).

const MM := 0.001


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
	var rings := [inner, pts, pts, inner]
	var ws := [-half, -half + bevel, half - bevel, half]
	for layer in 3:
		for i in n:
			var j := (i + 1) % n
			var e := pts[j] - pts[i]
			var out := Vector3(ws[layer] + ws[layer + 1], 0, 0).sign() * (0.0 if layer == 1 else 1.0)
			var hint := out + Vector3(0, -e.x, -e.y).normalized()
			var p0 := to3(rings[layer][i].x, rings[layer][i].y, center_w + ws[layer])
			var p1 := to3(rings[layer][j].x, rings[layer][j].y, center_w + ws[layer])
			var p2 := to3(rings[layer + 1][j].x, rings[layer + 1][j].y, center_w + ws[layer + 1])
			var p3 := to3(rings[layer + 1][i].x, rings[layer + 1][i].y, center_w + ws[layer + 1])
			_tri(st, p0, p1, p2, hint)
			_tri(st, p0, p2, p3, hint)
	var tris := Geometry2D.triangulate_polygon(inner)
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
		st.set_normal(n)
		st.add_vertex(p)
