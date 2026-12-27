extends "res://weapons/gun_model.gd"
## М-4: планка сверху, ребристое цевьё, высокая мушка, раздвижной приклад, голографический коллиматор.


func _init() -> void:
	super()
	muzzle = Kit.to3(500, 30, 0)
	eject = Kit.to3(46, 32, 16)
	mag_axis = Vector3(0, -0.99, -0.12)
	mag_base = Kit.to3(103, -190, 0)
	travel = 0.034
	support = Kit.to3(206, 4, 0)
	solids = [[23.0, [Vector2(130, 6), Vector2(300, 8), Vector2(300, 52), Vector2(130, 54)]]]
	charge = {"at": Kit.to3(30, 2, -20), "palm": Vector3(1, 0, 0), "fingers": Vector3(0, 0.3, -0.95)}
	_poly(self, [-100, -8, -84, -25, 44, -26, 44, 14, -100, 14], 25, 3, frame)
	_poly(self, [40, -48, 108, -44, 112, 14, 40, 14], 29, 3, frame) # горловина магазина
	_poly(self, [-98, 11, 124, 11, 124, 46, 118, 51, -98, 51], 29, 6, black)
	_box(self, -96, 49, 122, 54, 15, 1, black)
	for i in 18:
		_box(self, -93 + i * 12, 53, -87 + i * 12, 57.5, 20, 1, black)
	for w: float in [-14.6, 14.6]:
		_poly(self, [50, -36, 98, -34, 100, 4, 50, 4], 1.0, 0.4, frame, w)
		_rod(self, Vector2(-86, -2), w * 0.88, 3.2, 1.6, true, small)
		_rod(self, Vector2(34, -4), w * 0.88, 3.2, 1.6, true, small)
	_text(self, "BADTRIP M4", 5.2, Vector2(-32, 32), mark, 14.6)
	_box(self, 16, 22, 82, 41, 1.0, 0.3, dark, 14.4)
	_box(slide, 48, 23, 81, 40, 1.0, 0.3, bright, 14.8)
	_bar(self, [16, 20, 48, 19, 82, 20], 2.6, 3, 0.9, small, 14.8) # шторка окна
	_rod(self, Vector2(-14, 33), 17, 6, 10, true, small)
	_bar(self, [26, 6, 28, -4, 27, -14], 7, 3, 1, small, -13.8) # клавиша задержки
	_bar(self, [-40, -8, -30, -7, -20, -5], 5, 3, 1, small, -13.6)
	_rod(self, Vector2(-40, -8), -13.6, 4.6, 3.4, true, small)
	_box(self, -106, 43, -84, 50, 38, 1.6, small) # рукоятка взведения
	_box(self, -78, 56, -44, 63, 19, 1.4, small) # целик сложен: вместо него коллиматор
	# Коллиматор: корпус на планке и стекло под козырьком.
	_box(self, -28, 55, 68, 64, 27, 1.6, small)
	_poly(self, [-30, 62, 70, 62, 72, 68, 70, 82, 62, 85, -22, 85, -30, 78], 36, 3.4, black)
	for w: float in [-15.0, 15.0]:
		_rod(self, Vector2(-6, 60), w, 4.6, 5, true, small)
		_rod(self, Vector2(46, 60), w, 4.6, 5, true, small)
	for w: float in [-7.0, 7.0]:
		_rod(self, Vector2(-30.4, 72), w, 3.6, 2.4, false, small) # кнопки яркости
	_window(Vector2(34, 107), Vector2(25, 22), 5, 3.6, 40, black, {"ring": 0.026})
	# Цевьё.
	_rod(self, Vector2(129, 30), 0, 26, 10, false, small)
	_poly(self, [130, 8, 292, 9, 300, 14, 300, 46, 292, 51, 130, 52], 45, 15, plastic)
	for i in 11:
		_box(self, 138 + i * 14, 7, 144 + i * 14, 53, 47, 15.5, plastic)
	for w: float in [-23.2, 23.2]:
		_box(self, 138, 29.3, 290, 30.7, 1.2, 0.2, neon, w)
	_rod(self, Vector2(302, 30), 0, 20, 5, false, small)
	_rod(self, Vector2(386, 30), 0, 7.8, 180, false, black)
	# Мушка треугольником.
	_box(self, 326, 18, 364, 42, 19, 3, black)
	_bar(self, [330, 40, 338, 60, 344, 75], 6, 9, 1.6, black)
	_bar(self, [362, 40, 354, 60, 348, 75], 6, 9, 1.6, black)
	for w: float in [-7.0, 7.0]:
		_box(self, 340, 73, 351, 87, 3, 0.8, black, w)
	_box(self, 344, 73, 347, 84, 2.4, 0.5, small)
	_rod(self, Vector2(343.4, 83), 0, 1.5, 1.2, false, dot)
	_rod(self, Vector2(480, 30), 0, 11, 36, false, small)
	for i in 4:
		_box(self, 472 + i * 0.01, 28.4, 492, 31.6, 1.0, 0.2, dark, [-10.8, 10.8][i % 2])
	_rod(self, Vector2(498.4, 30), 0, 6.4, 0.8, false, dark)
	_grip([Vector2(-76, -18), Vector2(30, -18), Vector2(30, -26)], plastic, 26, false)
	_cheeks(_rubber(), 13.8)
	_guard(frame, 10)
	_trigger(small)
	_rod(self, Vector2(-160, 30), 0, 14.5, 130, false, black)
	_poly(self, [-160, 48, -330, 50, -338, 44, -336, -62, -322, -68, -286, -14, -160, 10], 34, 7, plastic)
	_part(mag, Kit.ribbon(Kit.curve([Vector2(74, -10), Vector2(75, -75), Vector2(83, -135), Vector2(101, -184)]), 59, 23, 2.6), frame)
	for w: float in [-11.6, 11.6]:
		_bar(mag, [62, -56, 64, -90, 72, -140, 88, -184], 3.4, 1.4, 0.5, frame, w)
		_bar(mag, [87, -56, 89, -88, 96, -134, 111, -174], 3.4, 1.4, 0.5, frame, w)
	_round(94, -7, 34)
	_part(mag, Kit.ribbon([Vector2(100.2, -181), Vector2(103.4, -189)], 65, 28, 2.4), small)
