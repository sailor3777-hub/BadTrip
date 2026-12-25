extends "res://weapons/gun_model.gd"
## ПП-91 «Кедр»: короткая штампованная коробка, магазин перед скобой, приклад сложен поверх.


func _init() -> void:
	super()
	muzzle = Kit.to3(178, 12, 0)
	eject = Kit.to3(70, 24, 16)
	mag_axis = Vector3(0, -0.995, -0.08)
	mag_base = Kit.to3(95, -186, 0)
	travel = 0.05
	charge = {"at": Kit.to3(96, 26, -26), "palm": Vector3(1, 0, 0), "fingers": Vector3(0, 0.25, -0.97)}
	_poly(self, [-98, -20, 124, -20, 132, -12, 132, 30, 126, 36, -92, 36, -98, 30], 30, 4, black)
	_box(self, 54, -40, 106, -16, 25, 2.5, black) # горловина магазина
	for w: float in [-15.1, 15.1]:
		_poly(self, [-86, -6, 44, -6, 48, -2, 44, 2, -86, 2, -90, -2], 1.6, 0.6, black, w) # выштамповка
		_box(self, -82, -14.6, 40, -13.4, 0.7, 0.2, neon, w)
		for c: Vector2 in [Vector2(-84, 22), Vector2(116, -8), Vector2(116, 24), Vector2(-60, -14)]:
			_rod(self, c, w, 2.4, 1.2, true, small)
	_box(self, 44, 14, 100, 29, 1.0, 0.3, dark, 14.8) # окно выброса
	_box(slide, 62, 15, 98, 28, 1.0, 0.3, bright, 15.0)
	_box(self, 40, 22.5, 104, 29.5, 1.0, 0.3, dark, -14.8) # прорезь рукоятки
	_rod(handle, Vector2(98, 26), -20, 3.4, 14, true, bright)
	_rod(handle, Vector2(98, 26), -26, 5.2, 7, true, small)
	_text(self, "КЕДР  9x18", 6.0, Vector2(-14, 12), mark, 15.1)
	_rod(self, Vector2(150, 12), 0, 7.6, 40, false, black)
	_rod(self, Vector2(168, 12), 0, 9.4, 16, false, small)
	_rod(self, Vector2(176.4, 12), 0, 5.0, 1.2, false, dark)
	# Прицел.
	_poly(self, [106, 35, 124, 35, 119, 50, 111, 50], 5, 1, small)
	_rod(self, Vector2(110.6, 47), 0, 1.3, 1.0, false, dot)
	for w: float in [-6.0, 6.0]:
		_box(self, -66, 34, -56, 49, 7, 1, small, w)
		_rod(self, Vector2(-66.4, 45.5), w, 1.3, 1.0, false, dot)
	# Сложенный приклад: две тяги по бокам сверху и затыльник спереди.
	for w: float in [-17.0, 17.0]:
		_bar(self, [-96, 16, -100, 30, -88, 40, -40, 41, 40, 41, 96, 41], 5, 3.4, 1.2, small, w)
		_rod(self, Vector2(-94, 14), w, 6, 4, true, small)
	_box(self, 92, 37, 100, 45, 38, 1.5, small)
	_grip([Vector2(-76, -16), Vector2(30, -16), Vector2(30, -26)], plastic, 25, false)
	_cheeks(_rubber(), 13.6)
	_guard(black, 9)
	_trigger(small)
	_part(mag, Kit.ribbon(Kit.curve([Vector2(80, -8), Vector2(81, -70), Vector2(86, -130), Vector2(94, -182)]), 34, 19, 2.6), black)
	for w: float in [-9.6, 9.6]:
		_bar(mag, [86, -44, 88, -90, 92, -130, 99, -174], 2.6, 1.4, 0.4, black, w)
		_bar(mag, [74, -44, 76, -90, 80, -130, 87, -174], 2.6, 1.4, 0.4, black, w)
	_round(88, -5)
	_part(mag, Kit.ribbon([Vector2(94.4, -180), Vector2(95.6, -187)], 40, 24, 2), small)
