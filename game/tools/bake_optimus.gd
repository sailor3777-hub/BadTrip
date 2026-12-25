extends "res://tools/bake_gunner.gd"
## Собирает Оптимуса: скелет, анимации и манекен берёт у готового стрелка, поверх надевает гладкие белые панели.
## Запуск: godot --headless --path game -s res://tools/bake_optimus.gd
## Результат: res://enemies/model/optimus.scn

const FROM := "res://enemies/model/gunner.scn"
const SAVE := "res://enemies/model/optimus.scn"
const BLACK := 2.0 # чёрное стекло
const METAL := 3.0 # приводы


func _initialize() -> void:
	var root: Node = load(FROM).instantiate()
	sk = root.get_node("Skeleton3D")
	var view: MeshInstance3D = sk.get_node("Body")
	skin = view.skin
	var mesh := ArrayMesh.new()
	for s in 2:
		_copy_surface(_headless(view.mesh, s), 0, mesh)
	_add_plates(mesh)
	for i in 3:
		mesh.surface_set_name(i, ["armor", "joints", "plates"][i])
	view.mesh = mesh
	root.name = "Optimus"
	var packed := PackedScene.new()
	packed.pack(root)
	print("сохранено: ", ResourceSaver.save(packed, SAVE, ResourceSaver.FLAG_COMPRESS))
	root.free()
	quit()


## Голова у Оптимуса своя: треугольники головы манекена выбрасываем.
func _headless(from: Mesh, s: int) -> ArrayMesh:
	var a := from.surface_get_arrays(s)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var keep := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if (v[idx[i]].y + v[idx[i + 1]].y + v[idx[i + 2]].y) / 3.0 < 1.585:
			keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	# Корпус чуть худеет: при наклонах он не должен протыкать панели.
	for i in v.size():
		var p := v[i]
		var k := smoothstep(1.13, 1.22, p.y) * smoothstep(1.53, 1.47, p.y) * smoothstep(0.24, 0.15, absf(p.x))
		v[i] = Vector3(p.x * (1.0 - 0.08 * k), p.y, lerpf(p.z, -0.015 + (p.z + 0.015) * 0.84, k))
	a[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


func _add_plates(mesh: ArrayMesh) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var up := Vector3.UP
	var fwd := Vector3.BACK # модель смотрит в +Z
	var all := Vector2(-180, 180)

	# Голова: яйцо, спереди чёрное стекло от лба до подбородка, вокруг белая скорлупа, в стыке огонёк.
	var hd := Vector3(0, 0, 0.008)
	var egg := [[1.565, 0.044, 0.062, 0.046], [1.60, 0.062, 0.088, 0.072], [1.66, 0.077, 0.102, 0.098], [1.73, 0.083, 0.106, 0.108],
		[1.785, 0.073, 0.092, 0.095], [1.822, 0.047, 0.060, 0.064], [1.838, 0.008, 0.010, 0.010]]
	shell("Head", [], hd, up, fwd, egg, 1.568, 1.834, all, METAL, 40, 20, -0.007)
	shell("Head", [], hd, up, fwd, egg, 1.578, 1.795, Vector2(-66, 66), BLACK, 28, 20)
	shell("Head", [], hd, up, fwd, egg, 1.59, 1.80, Vector2(74, 286), PLATE, 36, 18, 0.003)
	shell("Head", [], hd, up, fwd, egg, 1.80, 1.838, all, PLATE, 40, 8, 0.003)
	for x: float in [1.0, -1.0]:
		shell("Head", [], hd, up, fwd, egg, 1.60, 1.795, _order(x * 67.0, x * 73.0), GLOW, 3, 18, -0.001)
	var neck := Vector3(0, 0, -0.008)
	for y: float in [1.505, 1.528, 1.551]:
		shell("neck_01", [], neck, up, fwd, [[y, 0.054, 0.056, 0.058], [y + 0.016, 0.052, 0.054, 0.056]], y, y + 0.016, all, METAL, 28, 2)

	# Грудь и спина: широкие плечи, узкая талия, бока чёрные.
	var body := Vector3(0, 0, -0.015)
	var torso := ["spine_03", "spine_02", "clavicle_l", "clavicle_r"]
	var chest := [[1.19, 0.130, 0.132, 0.085], [1.27, 0.160, 0.147, 0.115], [1.35, 0.184, 0.155, 0.150], [1.42, 0.194, 0.146, 0.160], [1.49, 0.150, 0.098, 0.140]]
	shell("spine_03", torso, body, up, fwd, chest, 1.305, 1.478, Vector2(-74, 74), PLATE, 36, 16)
	shell("spine_03", torso, body, up, fwd, chest, 1.20, 1.299, Vector2(-70, 70), PLATE, 36, 10)
	shell("spine_03", torso, body, up, fwd, chest, 1.215, 1.478, Vector2(106, 254), PLATE, 36, 20)
	shell("spine_03", torso, body, up, fwd, chest, 1.26, 1.43, Vector2(177.5, 182.5), GLOW, 3, 10, 0.008)
	shell("spine_03", torso, body, up, fwd, chest, 1.436, 1.443, Vector2(-14, 14), GLOW, 10, 2, 0.010)
	var waist := [[1.03, 0.140, 0.126, 0.090], [1.11, 0.122, 0.132, 0.080], [1.19, 0.126, 0.130, 0.080]]
	for y: float in [1.045, 1.095, 1.145]:
		shell("spine_01" if y < 1.13 else "spine_02", ["spine_01", "spine_02"], body, up, fwd, waist, y, y + 0.042, Vector2(-62, 62), METAL, 24, 5)
	var hips := [[0.89, 0.125, 0.100, 0.100], [0.95, 0.165, 0.120, 0.120], [1.03, 0.146, 0.128, 0.098]]
	shell("pelvis", ["pelvis"], body, up, fwd, hips, 0.945, 1.03, Vector2(-58, 58), PLATE, 26, 8)
	shell("pelvis", ["pelvis"], body, up, fwd, hips, 0.93, 1.03, Vector2(110, 250), PLATE, 26, 9)

	for x: float in [1.0, -1.0]:
		var s := "l" if x > 0.0 else "r"
		var out := Vector3(x, 0, 0)
		# Рука. В позе покоя она разведена: «вперёд» для панелей значит вверх, то есть наружу у опущенной руки.
		var arm := _rest("upperarm_" + s)
		var elbow := _rest("lowerarm_" + s)
		var wrist := _rest("hand_" + s)
		var a := (elbow - arm).normalized()
		shell("upperarm_" + s, ["upperarm_" + s], arm, a, up, round_rings([[-0.05, 0.050], [-0.02, 0.074], [0.03, 0.084], [0.08, 0.077], [0.115, 0.062]]), -0.045, 0.112, Vector2(-140, 140), PLATE, 36, 14)
		shell("upperarm_" + s, ["upperarm_" + s], arm, a, up, round_rings([[0.12, 0.057], [0.17, 0.057], [0.23, 0.048]]), 0.122, 0.225, Vector2(-150, 150), PLATE, 32, 9)
		shell("lowerarm_" + s, [], elbow, a, up, round_rings([[-0.04, 0.047], [0.0, 0.051], [0.04, 0.047]]), -0.036, 0.036, all, METAL, 28, 6)
		a = (wrist - elbow).normalized()
		shell("lowerarm_" + s, ["lowerarm_" + s], elbow, a, up, round_rings([[0.045, 0.051], [0.10, 0.056], [0.17, 0.047], [0.24, 0.037]]), 0.045, 0.238, Vector2(-160, 160), PLATE, 32, 14)
		shell("hand_" + s, [], wrist, a, up, round_rings([[-0.03, 0.033], [0.0, 0.034]]), -0.028, -0.004, all, METAL, 24, 3)
		plate("hand_" + s, ["hand_" + s], wrist, a, up, 0.025, 0.085, func(_q: float) -> Vector2: return Vector2(-48, 48), 0.006, PLATE, 12, 6)

		# Нога. У левой наружу смотрит угол -90.
		var hip := _rest("thigh_" + s)
		var knee := _rest("calf_" + s)
		var ankle := _rest("foot_" + s)
		a = (knee - hip).normalized()
		shell("thigh_" + s, [], hip, out, up, round_rings([[0.05, 0.052], [0.09, 0.052], [0.1, 0.046]]), 0.05, 0.098, all, METAL, 32, 5)
		shell("thigh_" + s, ["thigh_" + s], hip, a, fwd, round_rings([[0.08, 0.088], [0.16, 0.092], [0.25, 0.079], [0.34, 0.062]]), 0.085, 0.335, _order(-x * 140.0, x * 68.0), PLATE, 36, 18)
		shell("calf_" + s, [], knee, out, up, round_rings([[-0.058, 0.040], [-0.045, 0.052], [0.045, 0.052], [0.058, 0.040]]), -0.056, 0.056, all, METAL, 32, 8)
		shell("calf_" + s, [], knee, out, up, round_rings([[0.055, 0.034], [0.064, 0.030]]), 0.054, 0.063, all, BLACK, 24, 2)
		a = (ankle - knee).normalized()
		shell("calf_" + s, ["calf_" + s], knee, a, fwd, [[0.055, 0.055, 0.060, 0.066], [0.14, 0.061, 0.060, 0.084], [0.25, 0.050, 0.050, 0.064], [0.37, 0.037, 0.041, 0.043]], 0.06, 0.365, Vector2(-160, 160), PLATE, 36, 20)
		shell("foot_" + s, [], ankle, out, up, round_rings([[-0.045, 0.030], [0.0, 0.034], [0.045, 0.030]]), -0.043, 0.043, all, METAL, 24, 5)
		# Ступня и отдельный носок.
		var sole := Vector3(ankle.x, 0.015, ankle.z)
		shell("foot_" + s, ["foot_" + s], sole, fwd, up, [[-0.07, 0.036, 0.050, 0.01], [0.0, 0.043, 0.072, 0.01], [0.08, 0.048, 0.066, 0.01], [0.14, 0.050, 0.050, 0.01]], -0.065, 0.135, Vector2(-88, 88), PLATE, 20, 12)
		shell("ball_" + s, ["ball_" + s], sole, fwd, up, [[0.14, 0.050, 0.048, 0.01], [0.19, 0.047, 0.040, 0.01], [0.235, 0.032, 0.024, 0.01]], 0.143, 0.232, Vector2(-88, 88), PLATE, 20, 8)
	st.commit(mesh)


## Круглые сечения: [место на оси, радиус].
func round_rings(list: Array) -> Array:
	return list.map(func(r: Array) -> Array: return [r[0], r[1], r[1], r[1]])


## Гладкая панель по сечениям [место на оси, полуширина, вперёд, назад]. Не глубже манекена из костей over.
func shell(bone: String, over: Array, base: Vector3, along: Vector3, front: Vector3, rings: Array, from: float, to: float,
		arc: Vector2, kind := PLATE, nx := 24, ny := 10, lift := 0.0) -> void:
	var side := along.cross(front).normalized()
	front = side.cross(along).normalized()
	var grid := []
	var outs := []
	const THICK := 0.005
	for j in ny + 1:
		var t := lerpf(from, to, float(j) / ny)
		var size := _section(rings, t)
		var row := PackedFloat32Array()
		var dirs := PackedVector3Array()
		for i in nx + 1:
			var a := deg_to_rad(lerpf(arc.x, arc.y, float(i) / nx))
			var d := front * cos(a) + side * sin(a)
			var deep := size.y if cos(a) > 0.0 else size.z
			var r := pow(pow(absf(cos(a)) / deep, 2.3) + pow(absf(sin(a)) / size.x, 2.3), -1.0 / 2.3)
			if not over.is_empty():
				r = maxf(r, _reach(over, base + along * t, d) + 0.009)
			dirs.append(d)
			row.append(r)
		grid.append(row)
		outs.append(dirs)
	for pass_i in (0 if over.is_empty() else 4): # манекен местами выпирает: разгладить
		var next := []
		for j in ny + 1:
			var row := PackedFloat32Array()
			for i in nx + 1:
				row.append((grid[j][i] * 2.0 + grid[j][maxi(i - 1, 0)] + grid[j][mini(i + 1, nx)] + grid[maxi(j - 1, 0)][i] + grid[mini(j + 1, ny)][i]) / 6.0)
			next.append(row)
		grid = next
	for j in ny + 1:
		for i in nx + 1:
			grid[j][i] = maxf(grid[j][i] + lift - THICK, 0.007)
	_sheet(bone, base, along, from, to, grid, outs, THICK, kind, nx, ny)


## Сечение в точке t: плавная кривая через соседние.
func _section(rings: Array, t: float) -> Vector3:
	var i := 0
	while i < rings.size() - 2 and t > rings[i + 1][0]:
		i += 1
	var at := func(k: int) -> Vector3:
		var r: Array = rings[clampi(k, 0, rings.size() - 1)]
		return Vector3(r[1], r[2], r[3])
	var k := clampf((t - rings[i][0]) / (rings[i + 1][0] - rings[i][0]), 0.0, 1.0)
	return at.call(i).cubic_interpolate(at.call(i + 1), at.call(i - 1), at.call(i + 2), k)
