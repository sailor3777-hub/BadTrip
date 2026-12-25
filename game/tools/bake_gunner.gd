extends SceneTree
## Собирает модель стрелка: манекен Quaternius (CC0) + бронепластины по его форме.
## Запуск: godot --headless --path game -s res://tools/bake_gunner.gd -- <путь к UAL1_Standard.glb>
## Результат: res://enemies/model/gunner.scn. Игре исходный glb не нужен.

const OUT := "res://enemies/model/gunner.scn"
const CLIPS := {
	"Idle_Loop": true, "Walk_Loop": true, "Jog_Fwd_Loop": true, "Pistol_Idle_Loop": true,
}
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]
# Вид поверхности для шейдера (UV2.x)
const PLATE := 0.0
const GLOW := 1.0

var sk: Skeleton3D
var skin: Skin
var verts: PackedVector3Array
var tri_by_bone := {} # кость -> список вершин треугольников
var st: SurfaceTool


func _initialize() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(OS.get_cmdline_user_args()[0], state)
	var src := doc.generate_scene(state)
	sk = src.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	skin = mi.skin
	var mesh := ArrayMesh.new()
	for s in 2:
		_copy_surface(mi.mesh, s, mesh)
	_add_plates(mesh)
	mesh.surface_set_name(0, "armor")
	mesh.surface_set_name(1, "joints")
	mesh.surface_set_name(2, "plates")

	var root := Node3D.new()
	root.name = "Gunner"
	sk.get_parent().remove_child(sk)
	for c in sk.get_children():
		sk.remove_child(c)
	sk.owner = null
	sk.name = "Skeleton3D"
	root.add_child(sk)
	sk.owner = root
	var view := MeshInstance3D.new()
	view.name = "Body"
	view.mesh = mesh
	view.skin = skin
	sk.add_child(view)
	view.owner = root
	view.skeleton = NodePath("..")
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var grip := {}
	var aim: Animation = ap.get_animation("Pistol_Idle_Loop")
	for t in aim.get_track_count():
		var bone := aim.track_get_path(t).get_subname(0)
		if _is_finger(bone) and aim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			grip[bone] = aim.rotation_track_interpolate(t, 0.0)
	for clip: String in CLIPS:
		var a: Animation = ap.get_animation(clip).duplicate(true)
		for t in range(a.get_track_count() - 1, -1, -1):
			var bone := a.track_get_path(t).get_subname(0)
			if _is_finger(bone) or a.track_get_type(t) == Animation.TYPE_SCALE_3D:
				a.remove_track(t)
			else:
				a.track_set_path(t, NodePath("Skeleton3D:" + bone))
		a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(clip, a)
	player.add_animation_library("", lib)
	root.add_child(player)
	player.owner = root
	# Пальцы всегда лежат на рукояти, в анимациях их нет.
	root.set_meta("grip", grip)
	var packed := PackedScene.new()
	packed.pack(root)
	print("сохранено: ", ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS), " вершин ", verts.size())
	for b: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "thigh_l", "calf_l", "foot_l", "ball_l"]:
		print(b, " ", sk.get_bone_global_rest(sk.find_bone(b)).origin)
	quit()


func _is_finger(bone: String) -> bool:
	return FINGERS.any(func(f: String) -> bool: return bone.begins_with(f)) or "leaf" in bone


func _copy_surface(from: Mesh, s: int, to: ArrayMesh) -> void:
	var a := from.surface_get_arrays(s)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	verts.append_array(v)
	var main := PackedInt32Array()
	for i in v.size():
		var best := 0
		for k in 4:
			if weights[i * 4 + k] > weights[i * 4 + best]:
				best = k
		main.append(bones[i * 4 + best])
	for i in range(0, idx.size(), 3):
		var key := skin.get_bind_name(main[idx[i]])
		if key == &"":
			key = sk.get_bone_name(skin.get_bind_bone(main[idx[i]]))
		if not tri_by_bone.has(key):
			tri_by_bone[key] = PackedVector3Array()
		for k in 3:
			tri_by_bone[key].append(v[idx[i + k]])
	# Место точки в позе покоя: по нему шейдер рисует швы и линии.
	var rest := PackedFloat32Array()
	for p in v:
		rest.append_array([p.x, p.y, p.z])
	a[Mesh.ARRAY_CUSTOM0] = rest
	a[Mesh.ARRAY_TANGENT] = null
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)


func _add_plates(mesh: ArrayMesh) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var torso := ["spine_03", "spine_02", "clavicle_l", "clavicle_r", "neck_01"]
	var up := Vector3.UP
	var fwd := Vector3.BACK # модель смотрит в +Z
	var chest := Vector3(0, 0, _rest("spine_03").z)
	# Грудь: две половины, спина, живот.
	for side: float in [-1.0, 1.0]:
		plate("spine_03", torso, chest, up, fwd, 1.245, 1.455, func(s: float) -> Vector2: return _order(side * 3.0, side * lerpf(84, 60, s)), 0.016)
		plate("spine_03", torso, chest, up, fwd, 1.21, 1.46, func(s: float) -> Vector2: return _order(180.0 - side * 14.0, 180.0 - side * lerpf(52, 62, s)), 0.015)
	plate("spine_03", torso, chest, up, fwd, 1.19, 1.47, func(_s: float) -> Vector2: return Vector2(170, 190), 0.034)
	plate("spine_03", torso, chest, up, fwd, 1.23, 1.42, func(_s: float) -> Vector2: return Vector2(176.5, 183.5), 0.038, GLOW)
	plate("spine_02", ["spine_01", "spine_02"], chest, up, fwd, 1.09, 1.18, func(s: float) -> Vector2: return Vector2(-1, 1) * lerpf(34, 48, s), 0.021)
	# Пояс и подсумки.
	var hips := Vector3(0, 0, _rest("pelvis").z)
	plate("pelvis", ["pelvis", "spine_01"], hips, up, fwd, 0.985, 1.025, func(_s: float) -> Vector2: return Vector2(-179, 179), 0.012, PLATE, 48, 2)
	for a: float in [62.0, 100.0, -62.0, -100.0, 160.0, -160.0]:
		plate("pelvis", ["pelvis", "spine_01"], hips, up, fwd, 0.94, 1.03, func(_s: float) -> Vector2: return Vector2(a - 13, a + 13), 0.042, PLATE, 6, 4)
	# Шлем: затылок с боками, лоб, челюсть, светящийся визор, наушники, гребень.
	var hd := Vector3(0, 0, _rest("Head").z + 0.02)
	var head := ["Head", "neck_01"]
	plate("Head", head, hd, up, fwd, 1.60, 1.79, func(s: float) -> Vector2: return Vector2(lerpf(72, 62, s), lerpf(288, 298, s)), 0.013, PLATE, 28, 8)
	plate("Head", head, hd, up, fwd, 1.722, 1.80, func(_s: float) -> Vector2: return Vector2(-72, 72), 0.015, PLATE, 16, 5)
	plate("Head", head, hd, up, fwd, 1.665, 1.718, func(s: float) -> Vector2: return Vector2(-1, 1) * lerpf(58, 70, s), 0.007, GLOW, 18, 3)
	plate("Head", head, hd, up, fwd, 1.575, 1.658, func(s: float) -> Vector2: return Vector2(-1, 1) * lerpf(38, 64, s), 0.016, PLATE, 14, 5)
	for a: float in [90.0, -90.0]:
		plate("Head", head, hd, up, fwd, 1.64, 1.72, func(_s: float) -> Vector2: return Vector2(a - 20, a + 20), 0.026, PLATE, 6, 5)
	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var arm := _rest("upperarm_" + s)
		var elbow := _rest("lowerarm_" + s)
		var wrist := _rest("hand_" + s)
		var along := (elbow - arm).normalized()
		var span := arm.distance_to(elbow)
		# Наплечник, два слоя.
		var arm_tris := ["upperarm_" + s, "clavicle_" + s]
		plate("upperarm_" + s, arm_tris, arm, along, up, -0.01, 0.115, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(82, 70, q), 0.022, PLATE, 16, 6)
		plate("upperarm_" + s, arm_tris, arm, along, up, 0.10, 0.18, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(72, 55, q), 0.013, PLATE, 14, 4)
		plate("upperarm_" + s, arm_tris, arm, along, up, 0.02, 0.09, func(_q: float) -> Vector2: return Vector2(-5, 5), 0.026, GLOW, 3, 3)
		# Наруч.
		along = (wrist - elbow).normalized()
		span = elbow.distance_to(wrist)
		plate("lowerarm_" + s, ["lowerarm_" + s], elbow, along, up, 0.05, span - 0.03, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(95, 75, q), 0.012, PLATE, 14, 7)
		plate("lowerarm_" + s, ["lowerarm_" + s], elbow, along, up, 0.09, span - 0.07, func(_q: float) -> Vector2: return Vector2(-6, 6), 0.016, GLOW, 3, 4)
		# Бедро, колено, голень, голенище.
		var hip := _rest("thigh_" + s)
		var knee := _rest("calf_" + s)
		var ankle := _rest("foot_" + s)
		along = (knee - hip).normalized()
		span = hip.distance_to(knee)
		var front := (fwd - along * fwd.dot(along)).normalized()
		var turn := -x if along.y < 0.0 else x # наружная сторона ноги
		plate("thigh_" + s, ["thigh_" + s], hip, along, front, 0.12, span - 0.08, func(q: float) -> Vector2: return _order(turn * lerpf(-40, -30, q), turn * lerpf(110, 80, q)), 0.013, PLATE, 16, 7)
		plate("calf_" + s, ["calf_" + s, "thigh_" + s], knee, along, front, -0.055, 0.055, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(48, 40, absf(q * 2.0 - 1.0)), 0.026, PLATE, 10, 6)
		along = (ankle - knee).normalized()
		span = knee.distance_to(ankle)
		front = (fwd - along * fwd.dot(along)).normalized()
		plate("calf_" + s, ["calf_" + s], knee, along, front, 0.07, span - 0.04, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(85, 62, q), 0.014, PLATE, 16, 8)
		plate("calf_" + s, ["calf_" + s], knee, along, front, 0.11, span - 0.10, func(_q: float) -> Vector2: return Vector2(-6, 6), 0.019, GLOW, 3, 5)
	st.commit(mesh)


func _rest(bone: String) -> Vector3:
	return sk.get_bone_global_rest(sk.find_bone(bone)).origin


func _order(a: float, b: float) -> Vector2:
	return Vector2(minf(a, b), maxf(a, b))


## Пластина, обёрнутая вокруг тела. Ось идёт от base вдоль along, угол 0 смотрит на front.
## Радиус берётся с самого манекена, поэтому броня сидит по фигуре.
func plate(bone: String, over: Array, base: Vector3, along: Vector3, front: Vector3, from: float, to: float,
		arc: Callable, thick: float, kind := PLATE, nx := 12, ny := 8) -> void:
	var side := along.cross(front).normalized()
	var grid := [] # строки точек на теле
	var outs := []
	for j in ny + 1:
		var s := float(j) / ny
		var c := base + along * lerpf(from, to, s)
		var limits: Vector2 = arc.call(s)
		var row := PackedFloat32Array()
		var dirs := PackedVector3Array()
		for i in nx + 1:
			var a := deg_to_rad(lerpf(limits.x, limits.y, float(i) / nx))
			var d := front * cos(a) + side * sin(a)
			dirs.append(d)
			row.append(_reach(over, c, d))
		# Дыры между деталями манекена заполняем соседями.
		for i in nx + 1:
			if row[i] < 0.0:
				var fill := 0.0
				var n := 0
				for k in nx + 1:
					if row[k] >= 0.0:
						fill += row[k]
						n += 1
				row[i] = fill / n if n > 0 else 0.06
		grid.append(row)
		outs.append(dirs)
	# Сгладить радиус, чтобы пластина была ровнее тела.
	for pass_i in 3:
		var next := []
		for j in ny + 1:
			var row := PackedFloat32Array()
			for i in nx + 1:
				var sum: float = grid[j][i] * 2.0
				sum += grid[j][maxi(i - 1, 0)] + grid[j][mini(i + 1, nx)] + grid[maxi(j - 1, 0)][i] + grid[mini(j + 1, ny)][i]
				row.append(maxf(sum / 6.0, grid[j][i] - 0.004))
			next.append(row)
		grid = next
	_sheet(bone, base, along, from, to, grid, outs, thick, kind, nx, ny)


## Лист с кромкой и скосом по готовым радиусам grid[строка][столбец] и направлениям outs.
func _sheet(bone: String, base: Vector3, along: Vector3, from: float, to: float, grid: Array, outs: Array,
		thick: float, kind: float, nx: int, ny: int) -> void:
	# Кромка утоплена в тело, дальше скос и верх.
	var gx := [0]
	gx.append_array(range(nx + 1))
	gx.append(nx)
	var gy := [0]
	gy.append_array(range(ny + 1))
	gy.append(ny)
	var pts := []
	for j in gy.size():
		var row := PackedVector3Array()
		for i in gx.size():
			var rim: bool = i == 0 or j == 0 or i == gx.size() - 1 or j == gy.size() - 1
			var c := base + along * lerpf(from, to, float(gy[j]) / ny)
			var r: float = grid[gy[j]][gx[i]] + (-0.006 if rim else thick)
			var p: Vector3 = c + outs[gy[j]][gx[i]] * r
			if not rim: # скос: верх чуть меньше основания
				var bevel := minf(thick * 0.45, 0.007)
				if j == 1: p += along * bevel
				if j == gy.size() - 2: p -= along * bevel
				var t: Vector3 = along.cross(outs[gy[j]][gx[i]])
				if i == 1: p += t * bevel
				if i == gx.size() - 2: p -= t * bevel
			row.append(p)
		pts.append(row)
	var w := gx.size()
	var h := gy.size()
	var bind := -1
	for i in skin.get_bind_count():
		var n := skin.get_bind_name(i)
		if n == StringName(bone) or (n == &"" and skin.get_bind_bone(i) == sk.find_bone(bone)):
			bind = i
	for j in h - 1:
		for i in w - 1:
			var top := i > 0 and j > 0 and i < w - 2 and j < h - 2
			var q := [[j, i], [j, i + 1], [j + 1, i + 1], [j + 1, i]]
			var flat: Vector3 = (pts[j + 1][i + 1] - pts[j][i]).cross(pts[j + 1][i] - pts[j][i + 1]).normalized()
			var out: Vector3 = outs[gy[j]][gx[i]]
			if flat.dot(out) < 0.0 and top:
				flat = -flat
			elif not top:
				var mid: Vector3 = (pts[j][i] + pts[j + 1][i + 1]) * 0.5
				if flat.dot(mid - pts[h / 2][w / 2]) < 0.0:
					flat = -flat
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var p0: Vector3 = pts[q[tri[0]][0]][q[tri[0]][1]]
				var p1: Vector3 = pts[q[tri[1]][0]][q[tri[1]][1]]
				var p2: Vector3 = pts[q[tri[2]][0]][q[tri[2]][1]]
				if (p2 - p0).cross(p1 - p0).length_squared() < 1e-14:
					continue
				var o := tri.duplicate()
				if (p2 - p0).cross(p1 - p0).dot(flat) < 0.0:
					o = [tri[0], tri[2], tri[1]]
				for k: int in o:
					var jj: int = q[k][0]
					var ii: int = q[k][1]
					var n := flat
					if top: # гладкая нормаль по соседям
						var du: Vector3 = pts[jj][mini(ii + 1, w - 2)] - pts[jj][maxi(ii - 1, 1)]
						var dv: Vector3 = pts[mini(jj + 1, h - 2)][ii] - pts[maxi(jj - 1, 1)][ii]
						n = du.cross(dv).normalized()
						if n.dot(flat) < 0.0:
							n = -n
					var p: Vector3 = pts[jj][ii]
					st.set_normal(n)
					st.set_uv(Vector2(float(gx[ii]) / nx, float(gy[jj]) / ny))
					st.set_uv2(Vector2(kind, 0.0 if top else 1.0))
					st.set_custom(0, Color(p.x, p.y, p.z))
					st.set_bones(PackedInt32Array([bind, 0, 0, 0]))
					st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
					st.add_vertex(p)


func _reach(over: Array, c: Vector3, d: Vector3) -> float:
	var far := -1.0
	for bone: String in over:
		var t: PackedVector3Array = tri_by_bone.get(StringName(bone), PackedVector3Array())
		for i in range(0, t.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(c, d, t[i], t[i + 1], t[i + 2])
			if hit != null:
				far = maxf(far, c.distance_to(hit))
	return far if far < 0.3 else 0.3
