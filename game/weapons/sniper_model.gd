extends "res://weapons/gun_model.gd"
## Снайперская винтовка с продольным затвором: светло-зелёная ложа, большой прицел, наклейка с фиолетовым глазом.

const AXIS := 26.0 # ось ствола


func _init() -> void:
	super()
	muzzle = Kit.to3(632, AXIS, 0)
	eject = Kit.to3(30, 34, 16)
	mag_axis = Vector3(0, -1, 0)
	mag_base = Kit.to3(84, -72, 0)
	travel = 0.075
	support = Kit.to3(212, -19, 0)
	solids = [[21.0, [Vector2(130, -22), Vector2(286, -17), Vector2(296, -8), Vector2(296, 16), Vector2(130, 16)]], [11.0, [Vector2(130, 14), Vector2(300, 14), Vector2(300, 37), Vector2(130, 37)]]]
	var green := steel(Color(0.37, 0.63, 0.30), 0.42, 0.0, 0.0)
	var violet := steel(Color(0.10, 0.03, 0.22), 0.06, 0.9, 0.0, 0.0, Color(0.45, 0.12, 1.0), 0.035)

	# Ложа с окном для большого пальца.
	_poly(self, [-84, -18, 40, -27, 46, -36, 122, -36, 132, -24, 286, -17, 296, -8, 296, 12, 290, 17, -84, 17], 42, 7, green)
	_poly(self, [-70, 21, -70, -13, -132, -22, -172, -58, -204, -68, -326, -98, -334, -92, -334, 18, -328, 24], 36, 8, green)
	_box(self, -250, 21, -130, 33, 27, 5, green) # щека приклада
	_box(self, -344, -98, -332, 24, 37, 4, plastic) # резиновый затыльник
	_grip([Vector2(-76, -14), Vector2(30, -14), Vector2(30, -26)], green, 30, false)
	for w: float in [-15.2, 15.2]:
		for i in 6: # насечка на рукояти
			var at: Vector2 = Vector2(-54, -52).lerp(Vector2(-71, -100), i / 5.0)
			_bar(self, [at.x + 14, at.y, at.x, at.y + 1, at.x - 13, at.y], 2.4, 1.6, 0.5, plastic, w)
	for w: float in [-20.8, 20.8]:
		for i in 4: # окна охлаждения на цевье
			_poly(self, [148 + i * 32, -4, 168 + i * 32, -4, 172 + i * 32, 0, 168 + i * 32, 5, 148 + i * 32, 5, 144 + i * 32, 0], 1.0, 0.3, dark, w)
		_sticker(Vector2(4, -7), w * 1.018, 38.0)
		_sticker(Vector2(-240, -28), signf(w) * 18.4, 74.0) # и большой глаз на прикладе

	# Ствольная коробка, ствол с долами и дульный тормоз.
	_rod(self, Vector2(34, AXIS), 0, 15, 212, false, black)
	_box(self, -2, 28, 74, 40, 1.0, 0.3, dark, 14.0)
	_rod(self, Vector2(230, AXIS), 0, 11.5, 190, false, black)
	_rod(self, Vector2(440, AXIS), 0, 9.5, 260, false, black)
	for w: float in [-9.4, 9.4]:
		_box(self, 330, AXIS - 1.4, 550, AXIS + 1.4, 1.0, 0.3, dark, w)
	_poly(self, [566, AXIS - 13, 630, AXIS - 13, 630, AXIS + 13, 566, AXIS + 13], 27, 5, small)
	for w: float in [-13.4, 13.4]:
		for i in 3:
			_box(self, 576 + i * 17, AXIS - 7, 585 + i * 17, AXIS + 7, 1.0, 0.3, dark, w)
	_rod(self, Vector2(630.4, AXIS), 0, 6.4, 0.8, false, dark)

	# Оптический прицел с фиолетовым просветлением линз.
	for u: float in [10.0, 104.0]:
		_box(self, u - 8, 38, u + 8, 58, 20, 2, small)
		_rod(self, Vector2(u, 70), 0, 17.6, 15, false, small)
	_rod(self, Vector2(54, 70), 0, 15, 200, false, black)
	_cone(Vector2(162, 70), 15, 25, 24)
	_rod(self, Vector2(198, 70), 0, 25, 50, false, black)
	_rod(self, Vector2(223, 70), 0, 22, 0.8, false, violet)
	_cone(Vector2(-52, 70), 20, 15, 18)
	_rod(self, Vector2(-74, 70), 0, 20, 28, false, black)
	_rod(self, Vector2(-88.2, 70), 0, 17, 0.8, false, violet)
	_ring(self, Vector2(-88, 70), 16.4, 19.6, small)
	_rod(self, Vector2(57, 70), 0, 9, 46, true, small)
	_rod(self, Vector2(57, 70), 24, 11, 6, true, small)
	_box(self, 48, 82, 66, 98, 18, 4, small)

	_guard(green, 13)
	_trigger(small)
	# Затвор вращается вокруг оси ствола, поэтому его ноль на этой оси.
	slide.position.y = AXIS * Kit.MM
	_rod(slide, Vector2(28, 0), 0, 12, 90, false, bright)
	_rod(slide, Vector2(-82, 0), 0, 12.5, 22, false, small)
	var arm := Node3D.new()
	slide.add_child(arm)
	arm.rotation.z = -0.55
	_rod(arm, Vector2(-66, 0), 28, 4.2, 36, true, bright)
	var knob := SphereMesh.new()
	knob.radius = 0.0095
	knob.height = 0.019
	_part(arm, knob, small).position = Kit.to3(-66, 0, 50)

	_box(mag, 50, -62, 118, -8, 25, 2.5, black)
	_round(112, -6, 48)
	_box(mag, 47, -72, 121, -62, 31, 2.5, plastic)


## Плавный переход между толщинами трубы: back радиус сзади, front спереди.
func _cone(at: Vector2, back: float, front: float, length: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = back * Kit.MM # верх цилиндра после поворота смотрит назад
	mesh.bottom_radius = front * Kit.MM
	mesh.height = length * Kit.MM
	mesh.radial_segments = 28
	var mi := _part(self, mesh, smooth)
	mi.position = Kit.to3(at.x, at.y, 0)
	mi.rotation.x = PI / 2


func _sticker(at: Vector2, w: float, height: float) -> void:
	var m := metal(Color.WHITE, 0.35, 0.0)
	m.albedo_texture = _eye()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.emission_enabled = true # чуть светится, чтобы глаз читался и в темноте
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.22
	var quad := QuadMesh.new()
	quad.size = Vector2(height * 1.6, height) * Kit.MM
	var mi := _part(self, quad, m)
	mi.position = Kit.to3(at.x, at.y, w)
	mi.rotation.y = PI / 2 * signf(w)


static var _eye_texture: Texture2D


## Наклейка: белая кайма по контуру, тёмное веко, фиолетовая радужка и узкий зрачок.
static func _eye() -> Texture2D:
	if _eye_texture:
		return _eye_texture
	var size := Vector2i(384, 240)
	var img := Image.create(size.x, size.y, true, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := Vector2(x + 0.5 - size.x * 0.5, y + 0.5 - size.y * 0.5) / (size.y * 0.5) # -1.6..1.6, -1..1
			# Миндаль: пересечение двух кругов. d < 0 внутри.
			var d := maxf(p.distance_to(Vector2(0, 0.72)), p.distance_to(Vector2(0, -0.72))) - 1.42
			var c := Color(0, 0, 0, 0)
			if d < 0.16:
				c = Color(0.96, 0.95, 1.0)
			if d < 0.08:
				c = Color(0.07, 0.02, 0.13)
			if d < -0.02:
				c = Color(0.93, 0.88, 1.0).lerp(Color(0.62, 0.45, 0.85), smoothstep(-0.30, -0.02, d))
				var r := p.length()
				if r < 0.60:
					var rays := 0.5 + 0.5 * sin(p.angle() * 34.0 + sin(p.angle() * 7.0) * 2.0)
					c = Color(0.30, 0.04, 0.62).lerp(Color(0.74, 0.32, 1.0), smoothstep(0.55, 0.18, r) * (0.55 + 0.45 * rays))
					if r > 0.54:
						c = Color(0.12, 0.01, 0.26)
					if Vector2(p.x * 2.3, p.y).length() < 0.42:
						c = Color(0.02, 0.0, 0.04)
				if p.distance_to(Vector2(-0.24, -0.26)) < 0.11 or p.distance_to(Vector2(0.24, 0.24)) < 0.05:
					c = Color.WHITE
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_eye_texture = ImageTexture.create_from_image(img)
	return _eye_texture
