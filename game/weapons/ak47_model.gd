extends "res://weapons/gun_model.gd"
## АК-47: дерево и воронёная сталь, кривой магазин, рукоятка затвора справа, коллиматор на боковой планке.


func _init() -> void:
	super()
	muzzle = Kit.to3(486, 20, 0)
	eject = Kit.to3(40, 26, 18)
	mag_axis = Vector3(0, -0.93, -0.36)
	mag_base = Kit.to3(146, -184, 0)
	travel = 0.06
	support = Kit.to3(196, -17, 0)
	solids = [[21.0, [Vector2(124, -20), Vector2(250, -14), Vector2(264, -8), Vector2(264, 20), Vector2(124, 20)]], [15.0, [Vector2(124, 18), Vector2(256, 18), Vector2(256, 48), Vector2(124, 48)]]]
	charge = {"at": Kit.to3(58, 24, 26), "palm": Vector3(0.1, -1, 0), "fingers": Vector3(0.93, 0.0, -0.36)}
	_poly(self, [-98, -25, 120, -25, 124, -20, 124, 16, -98, 16], 32, 2.4, black)
	_poly(self, [-98, 12, 72, 12, 72, 38, -86, 38, -98, 28], 31, 10, black) # крышка
	for i in 6:
		_box(self, -74 + i * 22, 14, -69 + i * 22, 39, 32.4, 10, black)
	for w: float in [-16.1, 16.1]:
		for c: Vector2 in [Vector2(-88, -14), Vector2(-88, 6), Vector2(-50, -16), Vector2(24, -14), Vector2(112, -4), Vector2(112, 10)]:
			_rod(self, c, w, 2.8, 1.4, true, small)
		_poly(self, [60, -8, 98, -8, 102, -4, 98, 2, 60, 2, 56, -4], 1.2, 0.4, dark, w)
	_text(self, "АК-47  7.62", 5.4, Vector2(-14, -8), mark, 16.1)
	_box(self, -8, 13, 70, 29, 1.0, 0.3, dark, 15.6)
	_box(slide, 10, 14, 68, 28, 2.4, 0.8, bright, 15.6)
	_rod(slide, Vector2(60, 22), 25, 4.2, 20, true, bright)
	_rod(slide, Vector2(60, 22), 35, 5.4, 4, true, bright)
	_bar(self, [-60, 7, -20, 4, 26, -2, 40, -4], 7, 2.2, 0.8, small, 17.4) # переводчик
	# Колодка прицела и планка.
	_poly(self, [70, 12, 122, 12, 122, 32, 112, 46, 78, 43, 70, 38], 27, 4, black)
	_bar(self, [74, 45, 96, 47, 118, 46], 4, 14, 1, small)
	for w: float in [-4.6, 4.6]:
		_box(self, 73, 44, 78, 53, 5.4, 0.8, small, w)
		_rod(self, Vector2(72.6, 50.6), w, 1.3, 1.0, false, dot)
	# Коллиматор: боковая планка слева, кронштейн над крышкой, открытое стекло.
	_box(self, -62, -10, 30, 6, 5, 1.2, small, -18.0)
	_poly(self, [-46, -6, 14, -6, 20, 44, 14, 52, -46, 52, -50, 44], 6, 1.6, black, -21.5)
	for u: float in [-34.0, 2.0]:
		_rod(self, Vector2(u, 4), -25.4, 5, 3, true, small)
	_poly(self, [-52, 44, 46, 44, 50, 48, 50, 56, 40, 62, -44, 62, -52, 56], 37, 3, black, -4.0)
	_box(self, -46, 60, 0, 68, 24, 2.4, small) # отсек батарейки
	_rod(self, Vector2(-24, 53), 16, 6, 5, true, small) # яркость
	_window(Vector2(26, 85), Vector2(24, 21), 7, 3.2, 26, black, {"chevron": 0.011, "tint": Color(0.75, 0.35, 0.15)})
	# Деревянное цевьё и накладка газовой трубки.
	_poly(self, [124, -20, 206, -20, 250, -14, 264, -8, 264, 19, 124, 19], 42, 10, wood)
	_poly(self, [126, 21, 254, 21, 254, 48, 126, 48], 31, 11, wood)
	for w: float in [-20.8, 20.8]:
		_box(self, 134, 6.4, 256, 7.8, 1.2, 0.2, neon, w)
	_box(self, 262, -10, 270, 24, 34, 3, small)
	_box(self, 254, 20, 262, 47, 26, 6, small)
	_rod(self, Vector2(296, 20), 0, 7.8, 360, false, black)
	_rod(self, Vector2(290, 36), 0, 7.2, 70, false, black)
	_poly(self, [300, 11, 330, 11, 322, 30, 326, 46, 304, 46], 19, 3, black)
	_rod(self, Vector2(352, 6), 0, 2.4, 190, false, small)
	_poly(self, [426, 10, 456, 10, 451, 30, 448, 44, 434, 44, 431, 30], 18, 3, black)
	for w: float in [-7.0, 7.0]:
		_poly(self, [434, 42, 448, 42, 447, 62, 437, 62], 3, 0.9, black, w)
	_rod(self, Vector2(440, 58), 0, 1.5, 1.2, false, dot)
	_box(self, 439, 42, 442.6, 59, 2.4, 0.5, small)
	_rod(self, Vector2(474, 20), 0, 10.5, 20, false, small)
	_rod(self, Vector2(484.4, 20), 0, 5.6, 0.8, false, dark)
	_grip([Vector2(-76, -20), Vector2(30, -20), Vector2(30, -26)], wood, 28, false, -114.0)
	_guard(black, 13)
	_trigger(small)
	_poly(self, [-96, 14, -96, -22, -150, -36, -318, -86, -326, -82, -322, 4], 36, 9, wood)
	# Магазин с рёбрами жёсткости.
	_part(mag, Kit.ribbon(Kit.curve([Vector2(80, -10), Vector2(86, -65), Vector2(105, -125), Vector2(141, -176)]), 60, 25, 3), black)
	for w: float in [-12.6, 12.6]:
		_bar(mag, [66, -46, 72, -78, 90, -134, 122, -184], 4, 1.8, 0.6, black, w)
		_bar(mag, [84, -46, 91, -76, 108, -127, 138, -170], 4, 1.8, 0.6, black, w)
		_bar(mag, [101, -46, 108, -74, 124, -119, 152, -160], 4, 1.8, 0.6, black, w)
	_round(100, -6, 36)
	_part(mag, Kit.ribbon([Vector2(139.6, -174), Vector2(144.6, -181)], 67, 30, 2.4), small)
