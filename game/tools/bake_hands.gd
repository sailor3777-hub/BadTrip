extends "res://tools/bake_gunner.gd"
## Кисти и предплечья для вида из глаз, из того же манекена Quaternius (CC0).
## Запуск: godot --headless --path game -s res://tools/bake_hands.gd -- <путь к UAL1_Standard.glb>
## Результат: res://weapons/model/hands.scn

const HANDS_OUT := "res://weapons/model/hands.scn"


func _initialize() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(OS.get_cmdline_user_args()[0], state)
	var src := doc.generate_scene(state)
	sk = src.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	skin = mi.skin
	var scrap := ArrayMesh.new()
	for s in 2:
		_copy_surface(mi.mesh, s, scrap) # запомнить форму тела для накладок

	var root := Node3D.new()
	root.name = "Hands"
	var out := Skeleton3D.new()
	out.name = "Skeleton3D"
	root.add_child(out)
	out.owner = root
	var index := {} # номер кости у манекена -> здесь
	var binds := Skin.new()
	for s: String in ["r", "l"]:
		var names := ["lowerarm_" + s, "hand_" + s]
		for f: String in ["thumb", "index", "middle", "ring", "pinky"]:
			for n in 3:
				names.append("%s_0%d_%s" % [f, n + 1, s])
		for n: String in names:
			var old := sk.find_bone(n)
			var i := out.add_bone(n)
			index[old] = i
			var parent := sk.get_bone_parent(old)
			if index.has(parent) and not n.begins_with("hand"): # кисть и предплечье двигаются сами по себе
				out.set_bone_parent(i, index[parent])
				out.set_bone_rest(i, sk.get_bone_rest(old))
			else:
				out.set_bone_rest(i, sk.get_bone_global_rest(old))
			out.reset_bone_pose(i)
			for b in skin.get_bind_count():
				if skin.get_bind_bone(b) == old or skin.get_bind_name(b) == StringName(n):
					binds.add_named_bind(n, skin.get_bind_pose(b))
	var mesh := ArrayMesh.new()
	for s in 2:
		_take(mi.mesh, s, index, mesh)
	skin = binds
	_add_guards(mesh)
	for i in 3:
		mesh.surface_set_name(i, ["leather", "stretch", "guards"][i])
	var view := MeshInstance3D.new()
	view.name = "Mesh"
	view.mesh = mesh
	view.skin = binds
	out.add_child(view)
	view.owner = root
	view.skeleton = NodePath("..")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(HANDS_OUT.get_base_dir()))
	var packed := PackedScene.new()
	packed.pack(root)
	print("сохранено: ", ResourceSaver.save(packed, HANDS_OUT, ResourceSaver.FLAG_COMPRESS))
	quit()


func _take(from: Mesh, s: int, index: Dictionary, to: ArrayMesh) -> void:
	var a := from.surface_get_arrays(s)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := {} # старая вершина -> новая
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nb := PackedInt32Array()
	var nw := PackedFloat32Array()
	var ni := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var inside := true
		for k in 3:
			var best := 0
			for j in 4:
				if weights[idx[t + k] * 4 + j] > weights[idx[t + k] * 4 + best]:
					best = j
			inside = inside and index.has(_bone_of(bones[idx[t + k] * 4 + best]))
		if not inside:
			continue
		for k in 3:
			var o := idx[t + k]
			if not keep.has(o):
				keep[o] = nv.size()
				nv.append(v[o])
				nn.append(nrm[o])
				var sum := 0.0
				for j in 4:
					var b := _bone_of(bones[o * 4 + j])
					var w := weights[o * 4 + j] if index.has(b) else 0.0
					nb.append(index.get(b, 0))
					nw.append(w)
					sum += w
				for j in 4:
					nw[-1 - j] /= sum
			ni.append(keep[o])
	print("поверхность ", s, ": вершин ", nv.size(), ", треугольников ", ni.size() / 3)
	_smooth(nv, nn, nb, nw, ni)
	var rest := PackedFloat32Array()
	for p in nv:
		rest.append_array([p.x, p.y, p.z])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_CUSTOM0] = rest
	out[Mesh.ARRAY_VERTEX] = nv
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_BONES] = nb
	out[Mesh.ARRAY_WEIGHTS] = nw
	out[Mesh.ARRAY_INDEX] = ni
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)


## Каждый треугольник делится на четыре, новые точки приподняты по нормалям: вблизи не видно граней.
func _smooth(v: PackedVector3Array, n: PackedVector3Array, b: PackedInt32Array, w: PackedFloat32Array, idx: PackedInt32Array) -> void:
	var soft := {} # общая нормаль точки, чтобы на жёстких рёбрах не было щелей
	for i in v.size():
		var key := v[i].snappedf(0.00005)
		soft[key] = soft.get(key, Vector3.ZERO) + n[i]
	var mids := {}
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var m := []
		for k in 3:
			var i := idx[t + k]
			var j := idx[t + (k + 1) % 3]
			var key := Vector2i(mini(i, j), maxi(i, j))
			if not mids.has(key):
				var p := (v[i] + v[j]) * 0.5
				var ni: Vector3 = soft[v[i].snappedf(0.00005)].normalized()
				var nj: Vector3 = soft[v[j].snappedf(0.00005)].normalized()
				p -= (ni * (p - v[i]).dot(ni) + nj * (p - v[j]).dot(nj)) * 0.5
				mids[key] = v.size()
				v.append(p)
				n.append((n[i] + n[j]).normalized())
				var from := i if i < j else j
				var sum := {}
				for q: int in [i, j]:
					for c in 4:
						sum[b[q * 4 + c]] = sum.get(b[q * 4 + c], 0.0) + w[q * 4 + c] * 0.5
				var order: Array = sum.keys()
				order.sort_custom(func(x: int, y: int) -> bool: return sum[x] > sum[y])
				var total := 0.0
				for c in mini(4, order.size()):
					total += sum[order[c]]
				for c in 4:
					b.append(order[c] if c < order.size() else b[from * 4])
					w.append(sum[order[c]] / total if c < order.size() else 0.0)
			m.append(mids[key])
		out.append_array([idx[t], m[0], m[2], m[0], idx[t + 1], m[1], m[2], m[1], idx[t + 2], m[0], m[1], m[2]])
	idx.clear()
	idx.append_array(out)


## Жёсткие накладки: тыльная сторона, костяшки, манжета и щиток предплечья.
func _add_guards(mesh: ArrayMesh) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	for s: String in ["r", "l"]:
		var along := Vector3.LEFT if s == "r" else Vector3.RIGHT
		var up := Vector3.UP
		var hand := ["hand_" + s]
		plate("hand_" + s, hand, _rest("hand_" + s), along, up, 0.034, 0.092, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(38, 62, q), 0.0045, PLATE, 14, 7)
		plate("hand_" + s, hand, _rest("hand_" + s), along, up, 0.046, 0.082, func(_q: float) -> Vector2: return Vector2(-7, 7), 0.0062, GLOW, 3, 3)
		for f: String in ["index", "middle", "ring", "pinky"]:
			for n in 2:
				var bone := "%s_0%d_%s" % [f, n + 1, s]
				var next := _rest("%s_0%d_%s" % [f, n + 2, s])
				var dir := (next - _rest(bone)).normalized()
				plate(bone, [bone], _rest(bone), dir, up, 0.008, _rest(bone).distance_to(next) - 0.006, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(62, 48, q), 0.0022, PLATE, 8, 4)
		var arm := "lowerarm_" + s
		var elbow := _rest(arm)
		var axis := (_rest("hand_" + s) - elbow).normalized()
		plate(arm, [arm], elbow, axis, up, 0.222, 0.258, func(_q: float) -> Vector2: return Vector2(-179.9, 179.9), 0.013, PLATE, 40, 3)
		plate(arm, [arm], elbow, axis, up, 0.06, 0.212, func(q: float) -> Vector2: return Vector2(-1, 1) * lerpf(100, 72, q), 0.012, PLATE, 20, 9)
		plate(arm, [arm], elbow, axis, up, 0.09, 0.195, func(_q: float) -> Vector2: return Vector2(-4, 4), 0.0145, GLOW, 3, 5)
	st.commit(mesh)


func _bone_of(bind: int) -> int:
	var b := skin.get_bind_bone(bind)
	return b if b >= 0 else sk.find_bone(skin.get_bind_name(bind))
