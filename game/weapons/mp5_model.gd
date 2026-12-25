extends "res://weapons/gun_model.gd"
## MP5: круглая коробка, трубка взвода над стволом, тонкий изогнутый магазин.


func _init() -> void:
	super()
	muzzle = Kit.to3(312, 12, 0)
	eject = Kit.to3(56, 26, 17)
	mag_axis = Vector3(0, -0.985, -0.17)
	mag_base = Kit.to3(119, -202, 0)
	travel = 0.045
	support = Kit.to3(200, -21, 0)
	solids = [[22.0, [Vector2(138, -20), Vector2(262, -17), Vector2(272, -8), Vector2(272, 24), Vector2(138, 24)]], [11.0, [Vector2(138, 20), Vector2(272, 20), Vector2(272, 46), Vector2(138, 46)]]]
	charge = {"at": Kit.to3(236, 36, -30), "palm": Vector3(0.9, -0.44, 0), "fingers": Vector3(0.1, 0.2, -0.97)}
	_poly(self, [-106, -2, 144, -2, 144, 44, -106, 44], 35, 13, black)
	for w: float in [-17.4, 17.4]:
		_box(self, -92, 18, 30, 21, 1.6, 0.6, black, w)
		_box(self, 96, 18, 138, 21, 1.6, 0.6, black, w)
	_box(self, 32, 12, 90, 30, 1.2, 0.3, dark, 17.2)
	_box(slide, 50, 13, 88, 29, 1.2, 0.3, bright, 17.4)
	_text(self, "BADTRIP MP5", 5.0, Vector2(-34, 9), mark, 17.6)
	# Трубка взвода с рукояткой слева.
	_rod(self, Vector2(208, 34), 0, 10.5, 136, false, black)
	_rod(self, Vector2(277, 34), 0, 8.0, 4, false, small)
	_box(self, 176, 31.6, 254, 36.4, 1.4, 0.4, dark, -10.4)
	_bar(handle, [236, 34, 240, 35, 246, 37], 7, 5, 1.4, small, -28)
	_rod(handle, Vector2(238, 34), -19, 3.6, 20, true, small)
	# Цевьё с продольными рёбрами.
	_poly(self, [138, -20, 262, -17, 272, -8, 272, 22, 138, 24], 44, 12, plastic)
	for w: float in [-21.6, 21.6]:
		for i in 3:
			_box(self, 146, -8 + i * 8, 262, -5 + i * 8, 1.8, 0.7, plastic, w)
		_box(self, 148, 16.4, 258, 17.8, 1.2, 0.2, neon, w)
	_rod(self, Vector2(290, 12), 0, 7.6, 40, false, black)
	_rod(self, Vector2(300, 12), 0, 9.4, 5, false, small)
	_rod(self, Vector2(310.4, 12), 0, 4.8, 0.6, false, dark)
	# Мушка в кольце и барабан целика.
	_box(self, 262, 40, 278, 50, 8, 1.5, small)
	_ring(self, Vector2(270, 59), 9, 12, small)
	_box(self, 268, 48, 272, 59, 2.4, 0.5, small)
	_rod(self, Vector2(267.6, 59), 0, 1.4, 1.0, false, dot)
	_box(self, -86, 42, -56, 49, 16, 1.5, small)
	_rod(self, Vector2(-71, 54), 0, 8.5, 15, true, small)
	for w: float in [-5.6, 5.6]:
		_rod(self, Vector2(-80, 54), w, 1.4, 1.2, false, dot)
	# Спусковая коробка и горловина.
	_poly(self, [-104, 4, 58, 4, 52, -20, 36, -27, -78, -27, -104, -12], 31, 4, plastic)
	_box(self, 58, -36, 112, 4, 26, 2.5, black)
	for w: float in [-15.8, 15.8]:
		_bar(self, [-34, -10, -22, -9, -8, -4], 5, 3.6, 1, small, w * 1.06)
		_rod(self, Vector2(-34, -10), w * 1.06, 5, 4, true, small)
		_rod(self, Vector2(-12, -14), w, 1.4, 0.6, true, mark)
		_rod(self, Vector2(-6, -9), w, 1.4, 0.6, true, red)
	_grip([Vector2(-76, -20), Vector2(30, -20), Vector2(30, -26)], plastic, 27, false)
	_cheeks(_rubber(), 14.0)
	_guard(plastic, 12)
	_trigger(small)
	_poly(self, [-104, 38, -104, 0, -140, -8, -318, -74, -330, -70, -328, 36], 34, 8, plastic)
	_part(mag, Kit.ribbon(Kit.curve([Vector2(84, -6), Vector2(86, -80), Vector2(97, -145), Vector2(117, -198)]), 35, 20, 2.6), black)
	for w: float in [-10.1, 10.1]:
		_bar(mag, [84, -48, 87, -90, 98, -145, 115, -190], 3, 1.4, 0.4, black, w)
	_round(92, -3)
	_part(mag, Kit.ribbon([Vector2(116.4, -196), Vector2(119.4, -203)], 41, 25, 2), small)
