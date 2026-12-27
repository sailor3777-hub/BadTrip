extends "res://tools/bake_spetsnaz.gd"
## Общее для фигур из Microsoft Rocketbox (MIT): чтение FBX, перенос на наш скелет, подготовка картинок.
## Исходники (в git их нет): art_source/rocketbox/<имя>/

const SOURCE := "res://../art_source/rocketbox/"
# Высота в исходной фигуре -> высота на нашем скелете (туловище и шея).
const SPINE_MAP := [[0.0, 0.0], [0.923, 0.932], [1.044, 1.05], [1.168, 1.174], [1.289, 1.315], [1.38, 1.425], [1.454, 1.488], [1.522, 1.595], [2.0, 2.073]]
const HEAD_UP := 0.073 # голова едет целиком: глаза оказываются в центре зоны попадания
const DIGITS := ["thumb", "index", "middle", "ring", "pinky"]

var src: Skeleton3D
var moves := [] # на кость исходника: [наша кость, преобразование или null, если считается по месту]
var folder := "" # папка исходника на диске
var prefix := "" # начало имён картинок


## Стрелок, на чей скелет переносим: sk и skin берутся у него.
func _open() -> Node:
	var root: Node = load(FROM).instantiate()
	sk = root.get_node("Skeleton3D")
	skin = (sk.get_node("Body") as MeshInstance3D).skin
	_binds = {}
	return root


## Читает фигуру и считает перенос костей: [вся сцена, сетка].
func _source(model_name: String, tex_prefix: String) -> Array:
	folder = ProjectSettings.globalize_path(SOURCE).simplify_path() + "/" + model_name + "/"
	prefix = tex_prefix
	var doc := FBXDocument.new()
	var state := FBXState.new()
	# В FBX прописаны чужие пути к картинкам: движок ругнётся, картинки берём сами.
	state.handle_binary_image = FBXState.HANDLE_BINARY_DISCARD_TEXTURES
	doc.append_from_file(folder + model_name + ".fbx", state)
	var scene := doc.generate_scene(state)
	src = scene.find_children("*", "Skeleton3D", true, false)[0]
	# Подробная сетка в файле может быть не одна: берём самую большую.
	var model: MeshInstance3D = null
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if model == null or mi.mesh.surface_get_array_len(0) > model.mesh.surface_get_array_len(0):
			model = mi
	_plan()
	return [scene, model]


# --- Перенос на наш скелет ---

func _at(bone: String) -> Vector3:
	return src.get_bone_global_rest(src.find_bone("Bip01 " + bone)).origin


## Кость: из точки from в точку to, поворот turn, вдоль axis растянуть в k раз, поперёк в wide.
func _shift(from: Vector3, to: Vector3, turn: Basis, axis: Vector3, k: float, wide := 1.0) -> Transform3D:
	var d := axis.normalized()
	var grow := Basis(d * d.x, d * d.y, d * d.z) * (k - wide)
	var scale := Basis(Vector3(wide, 0, 0) + grow.x, Vector3(0, wide, 0) + grow.y, Vector3(0, 0, wide) + grow.z)
	return Transform3D(turn * scale, to) * Transform3D(Basis(), -from)


## Звено: сустав joint смотрит на next, у нас это кость ours, смотрящая на child.
func _limb(joint: String, next: String, ours: String, child: String) -> Transform3D:
	var was := _at(next) - _at(joint)
	var now := _rest(child) - _rest(ours)
	return _shift(_at(joint), _rest(ours), Basis(Quaternion(was.normalized(), now.normalized())), was, now.length() / was.length())


## Ладонь по двум направлениям: вдоль пальцев и поперёк, к большому пальцу.
static func _frame(along: Vector3, across: Vector3) -> Basis:
	var x := along.normalized()
	var y := (across - x * across.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


func _plan() -> void:
	var turned := {} # сторона -> поворот кисти
	var spine := {"Pelvis": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03", "Neck": "neck_01"}
	for i in src.get_bone_count():
		var bone := src.get_bone_name(i).trim_prefix("Bip01").strip_edges()
		var p := i
		while p >= 0 and src.get_bone_name(p) != "Bip01 Head":
			p = src.get_bone_parent(p)
		if p >= 0: # голова и всё лицо
			moves.append(["Head", Transform3D(Basis(), Vector3(0, HEAD_UP, 0))])
			continue
		if spine.has(bone) or bone == "" or bone == "Footsteps":
			moves.append([spine.get(bone, "pelvis"), null])
			continue
		var side := bone.left(1)
		var s := side.to_lower()
		var part := bone.substr(2)
		match part:
			"Clavicle":
				moves.append(["clavicle_" + s, null])
			"UpperArm":
				moves.append(["upperarm_" + s, _limb(bone, side + " Forearm", "upperarm_" + s, "lowerarm_" + s)])
			"Forearm":
				moves.append(["lowerarm_" + s, _limb(bone, side + " Hand", "lowerarm_" + s, "hand_" + s)])
			"Thigh":
				moves.append(["thigh_" + s, _limb(bone, side + " Calf", "thigh_" + s, "calf_" + s)])
			"Calf":
				moves.append(["calf_" + s, _limb(bone, side + " Foot", "calf_" + s, "foot_" + s)])
			"Foot", "Toe0": # ступни у исходника развёрнуты носками наружу
				var toe := _at(side + " Toe0") - _at(side + " Foot")
				var ball := _rest("ball_" + s) - _rest("foot_" + s)
				var yaw := atan2(ball.x, ball.z) - atan2(toe.x, toe.z)
				moves.append(["foot_" + s if part == "Foot" else "ball_" + s,
					Transform3D(Basis(Vector3.UP, yaw), _rest("foot_" + s)) * Transform3D(Basis(), -_at(side + " Foot"))])
			"Hand":
				var was := _frame(_at(side + " Finger2") - _at(bone), _at(side + " Finger1") - _at(side + " Finger4"))
				var now := _frame(_rest("middle_01_" + s) - _rest("hand_" + s), _rest("index_01_" + s) - _rest("pinky_01_" + s))
				turned[side] = now * was.transposed()
				var stretch := Basis.from_scale(Vector3(1.2, 1.12, 1.1))
				moves.append(["hand_" + s, Transform3D(now * stretch * was.transposed(), _rest("hand_" + s)) * Transform3D(Basis(), -_at(bone))])
			_:
				# Пальцы: Finger<палец><фаланга>, у первой фаланги номера нет.
				var digit := int(part.substr(6, 1))
				var joint := int(part.substr(7, 1)) if part.length() > 7 else 0
				var root_name := side + " Finger%d" % digit
				var chain := [root_name, root_name + "1", root_name + "2"]
				var k := mini(joint, 1)
				var was := _at(chain[k + 1]) - _at(chain[k])
				var ours := "%s_0%d_%s" % [DIGITS[digit], joint + 1, s]
				var next := "%s_0%d_%s" % [DIGITS[digit], joint + 2, s] if joint < 2 else "%s_04_leaf_%s" % [DIGITS[digit], s]
				var now := _rest(next) - _rest(ours)
				var hand: Basis = turned[side]
				var turn := Basis(Quaternion((hand * was).normalized(), now.normalized())) * hand
				var long := clampf(now.length() / was.length(), 0.9, 1.45) if joint < 2 else 1.2
				moves.append([ours, _shift(_at(bone), _rest(ours), turn, was, long, 1.1)])


func _height(y: float) -> float:
	for i in range(1, SPINE_MAP.size()):
		if y <= SPINE_MAP[i][0]:
			return remap(y, SPINE_MAP[i - 1][0], SPINE_MAP[i][0], SPINE_MAP[i - 1][1], SPINE_MAP[i][1])
	return y + SPINE_MAP[-1][1] - SPINE_MAP[-1][0]


func _moved(bone: int, v: Vector3) -> Vector3:
	if moves[bone][1] != null:
		return (moves[bone][1] as Transform3D) * v
	var out := Vector3(v.x, _height(v.y), v.z)
	if (moves[bone][0] as String).begins_with("clavicle"):
		var k := clampf((absf(v.x) - 0.03) / 0.142, 0.0, 1.0)
		out += Vector3(signf(v.x) * 0.02, 1.441 - _height(1.38), 0.0) * k
	return out


func _turned(bone: int, n: Vector3) -> Vector3:
	if moves[bone][1] == null:
		return n
	return ((moves[bone][1] as Transform3D).basis.inverse().transposed() * n).normalized()


## Ставит поверхность в нашу позу покоя по её же весам и отдаёт веса нашим костям.
func _move_surface(model: MeshInstance3D, s: int, to: ArrayMesh) -> void:
	var a := model.mesh.surface_get_arrays(s)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tan: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] else PackedFloat32Array()
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var from_bind := [] # привязка исходника -> [кость, из сетки в позу исходника]
	for i in model.skin.get_bind_count():
		var b := model.skin.get_bind_bone(i)
		if b < 0:
			b = src.find_bone(model.skin.get_bind_name(i))
		from_bind.append([b, src.get_bone_global_rest(b) * model.skin.get_bind_pose(i)])
	var rest := PackedFloat32Array()
	var new_bones := PackedInt32Array()
	var new_weights := PackedFloat32Array()
	var gone := []
	for i in v.size():
		var point := Vector3.ZERO
		var normal := Vector3.ZERO
		var along := Vector3.ZERO
		var mine := {}
		var total := 0.0
		for k in per:
			var w := weights[i * per + k]
			if w <= 0.0:
				continue
			var bind: Array = from_bind[bones[i * per + k]]
			var there: Transform3D = bind[1]
			point += _moved(bind[0], there * v[i]) * w
			normal += _turned(bind[0], (there.basis * n[i]).normalized()) * w
			if not tan.is_empty():
				along += _turned(bind[0], (there.basis * Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])).normalized()) * w
			var ours: String = moves[bind[0]][0]
			mine[ours] = mine.get(ours, 0.0) + w
			total += w
		point /= total
		normal = normal.normalized()
		gone.append(_drop(s, point))
		point = _tuck(s, point)
		v[i] = point
		n[i] = normal
		if not tan.is_empty():
			along = (along - normal * along.dot(normal)).normalized()
			tan[i * 4] = along.x
			tan[i * 4 + 1] = along.y
			tan[i * 4 + 2] = along.z
		rest.append_array([point.x, point.y, point.z])
		var list := mine.keys()
		list.sort_custom(func(x: String, y: String) -> bool: return mine[x] > mine[y])
		var sum := 0.0
		for k in mini(4, list.size()):
			sum += mine[list[k]]
		for k in 4:
			new_bones.append(_bind(list[k]) if k < list.size() else 0)
			new_weights.append(mine[list[k]] / sum if k < list.size() else 0.0)
	var keep := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if not (gone[idx[i]] and gone[idx[i + 1]] and gone[idx[i + 2]]):
			keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	if not tan.is_empty():
		out[Mesh.ARRAY_TANGENT] = tan
	out[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
	out[Mesh.ARRAY_CUSTOM0] = rest
	out[Mesh.ARRAY_BONES] = new_bones
	out[Mesh.ARRAY_WEIGHTS] = new_weights
	out[Mesh.ARRAY_INDEX] = keep
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)


## Поправка точки после переноса: спрятать под одежду. s: поверхность исходника.
func _tuck(_s: int, p: Vector3) -> Vector3:
	return p


## Точка не нужна: треугольник из одних таких выбрасывается.
func _drop(_s: int, _p: Vector3) -> bool:
	return false


# --- Картинки ---

func _tga(file: String, size: int) -> Image:
	var img := Image.load_from_file(folder + prefix + "_" + file + ".tga")
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != size:
		img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return img


## Сжатая картинка с уровнями, лежит прямо внутри модели.
func _texture(img: Image, normal := false) -> ImageTexture:
	img.generate_mipmaps()
	img.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_SRGB)
	return ImageTexture.create_from_image(img)
