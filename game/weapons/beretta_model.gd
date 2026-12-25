extends "res://weapons/gun_model.gd"
## Модель по пропорциям Beretta 92: открытый сверху затвор, ствол, рукоять со щёчками.


func _init() -> void:
	super()
	var grip := _rubber()
	# Затвор с вырезом сверху, в котором виден ствол. Снизу он шире, кверху скошен.
	var side := [Vector2(-76, -11), Vector2(122, -11), Vector2(122, 6), Vector2(118.5, 9), Vector2(97, 9),
		Vector2(91, 0), Vector2(26, 0), Vector2(17, 9), Vector2(-71, 9), Vector2(-76, 4)]
	_part(slide, Kit.extrude(side, 27, 1.6), black)
	_part(slide, Kit.extrude([Vector2(16.5, 7), Vector2(12, 13.6), Vector2(-68, 13.6), Vector2(-72, 7)], 23, 3.6), black)
	_part(slide, Kit.extrude([Vector2(97, 7), Vector2(101, 13.6), Vector2(116, 13.6), Vector2(119.5, 7)], 23, 3.6), black)
	# Выборка вдоль борта и насечка под пальцы.
	for w: float in [-13.5, 13.5]:
		_part(slide, Kit.extrude([Vector2(-34, -6.4), Vector2(112, -6.4), Vector2(112, -5.2), Vector2(-34, -5.2)], 0.5, 0.1, w), dark)
		for i in 9:
			var u := -71.0 + i * 3.5
			_part(slide, Kit.extrude([Vector2(u, -8), Vector2(u + 1.9, -8), Vector2(u + 3.6, 7), Vector2(u + 1.7, 7)], 1.7, 0.6, w), black)
	# Предохранитель: ось, рычаг и красная точка.
	for w: float in [-15.0, 15.0]:
		_part(slide, Kit.ribbon(Kit.curve([Vector2(-37, 4), Vector2(-29, 4.5), Vector2(-21, 1), Vector2(-16, -1)]), 5.4, 3.4, 1.1, w), small)
		_rod(slide, Vector2(-37, 4), w, 4.6, 4.2, true, small)
		_rod(slide, Vector2(-37, 4), w * 1.145, 1.5, 0.4, true, dark)
		_rod(slide, Vector2(-29, -4.5), w * 0.91, 1.1, 0.5, true, red)
	# Мушка и целик со светящимися точками.
	_part(slide, Kit.extrude([Vector2(102, 12.5), Vector2(116, 12.5), Vector2(112, 18), Vector2(106, 18.4)], 3.4, 0.7), small)
	_rod(slide, Vector2(105.0, 16.0), 0, 1.1, 1.0, false, dot)
	_part(slide, Kit.extrude([Vector2(-68, 12.5), Vector2(-53, 12.5), Vector2(-56, 14.6), Vector2(-67, 14.6)], 20, 0.8), small)
	for w: float in [-5.8, 5.8]:
		_part(slide, Kit.extrude([Vector2(-67, 13.6), Vector2(-56, 13.6), Vector2(-59, 18.6), Vector2(-66.4, 18.6)], 7.0, 0.8, w), small)
		_rod(slide, Vector2(-66.8, 16.1), w, 1.2, 1.0, false, dot)
	_part(slide, Kit.extrude([Vector2(-12, 3), Vector2(13, 3), Vector2(13, 6.4), Vector2(-12, 6.4)], 1.6, 0.5, 13.2), bright) # выбрасыватель
	_text(slide, "BADTRIP", 6.4, Vector2(52, -2.6), mark)
	_text(slide, "MOD. 92  9 MM", 3.2, Vector2(1, 3.8), mark)

	# Ствол с дульным срезом, казённик и направляющая пружины.
	_rod(self, Vector2(69, 0), 0, 7.0, 118, false, bright)
	_rod(self, Vector2(127.2, 0), 0, 6.2, 2.4, false, bright)
	_rod(self, Vector2(128.45, 0), 0, 4.6, 0.3, false, dark)
	_part(self, Kit.extrude([Vector2(6, -6), Vector2(31, -6), Vector2(31, 6.6), Vector2(28, 8), Vector2(6, 8)], 15, 2.4), bright)
	_rod(slide, Vector2(122.2, -7.0), 0, 3.0, 0.8, false, bright)

	# Рамка. Спинка и передняя грань рукояти плавные, под стволом светится тонкая линия.
	var back := Kit.curve([Vector2(-99, -111), Vector2(-91, -88), Vector2(-84, -64), Vector2(-78, -44), Vector2(-80, -33), Vector2(-90, -24), Vector2(-93, -19), Vector2(-87, -14)])
	var front := Kit.curve([Vector2(-18, -29), Vector2(-24, -39), Vector2(-31, -56), Vector2(-36, -74), Vector2(-42, -96), Vector2(-46, -112)])
	_part(self, Kit.extrude([Vector2(-78, -11), Vector2(98, -11), Vector2(98, -16), Vector2(88, -25), Vector2(30, -27)] + front
		+ [Vector2(-50, -116), Vector2(-96, -116)] + back, 25, 3.4), frame)
	for w: float in [-12.6, 12.6]:
		_part(self, Kit.extrude([Vector2(34, -19), Vector2(91, -18), Vector2(91, -16.8), Vector2(34, -17.8)], 0.7, 0.2, w), neon)
	for i in 5: # насечка спереди на рукояти
		var at: Vector2 = Vector2(-31, -58).lerp(Vector2(-43, -102), i / 4.0)
		_rod(self, at, 0, 1.6, 17, true, frame)
	for w: float in [-14.2, 14.2]:
		_part(self, Kit.extrude(Kit.curve([Vector2(-29, -40), Vector2(-50, -37.5), Vector2(-71, -40)]) + Kit.curve([Vector2(-78, -62), Vector2(-85, -86), Vector2(-91, -108)])
			+ Kit.curve([Vector2(-52, -109), Vector2(-45, -88), Vector2(-39, -68)]), 6.4, 2.8, w), grip)
		for c: Vector2 in [Vector2(-49, -46), Vector2(-72, -101)]:
			_rod(self, c, w * 1.19, 3.6, 1.6, true, bright)
			_rod(self, c, w * 1.245, 1.8, 0.4, true, dark)
		_rod(self, Vector2(-61, -74), w * 1.19, 6.4, 1.2, true, small)
		_rod(self, Vector2(-61, -74), w * 1.225, 4.4, 0.6, true, neon)
		_rod(self, Vector2(-61, -74), w * 1.235, 3.2, 0.7, true, small)
	_part(self, Kit.ribbon(Kit.curve([
		Vector2(37, -23), Vector2(42.5, -34), Vector2(45, -47), Vector2(38, -57), Vector2(14, -60.5),
		Vector2(-8, -58), Vector2(-20, -50), Vector2(-26, -40)]), 4.0, 10, 1.7), frame)
	# Затворная задержка, рычаг разборки, кнопка магазина.
	_part(self, Kit.ribbon(Kit.curve([Vector2(-36, -14), Vector2(-24, -13.6), Vector2(-6, -16), Vector2(22, -17)]), 4.6, 2.8, 1.0, -13.4), small)
	_rod(self, Vector2(22, -17), -13.4, 3.4, 3.2, true, small)
	_part(self, Kit.ribbon([Vector2(36, -20), Vector2(47, -21)], 5, 2.6, 0.9, -13.4), small)
	_rod(self, Vector2(-24, -36), -13.4, 3.8, 3.4, true, small)
	_rod(self, Vector2(-24, -36), -15.2, 2.6, 0.5, true, dark)

	trigger.position = Kit.to3(4, -25, 0)
	_part(trigger, Kit.ribbon(Kit.curve([Vector2(0, 0), Vector2(-3, -10), Vector2(-2, -19), Vector2(3, -26)]), 4.2, 7.0, 1.6), bright)
	hammer.position = Kit.to3(-76, -9, 0)
	_part(hammer, Kit.ribbon(Kit.curve([Vector2(2, 0), Vector2(-4, 9), Vector2(-11, 16)]), 6, 6, 1.4), small)
	_rod(hammer, Vector2(-11, 16), 0, 5, 6.4, true, small)
	_rod(hammer, Vector2(-11, 16), 0, 2.2, 6.8, true, dark)

	# Магазин: корпус с окошками, пятка и верхний патрон.
	_part(mag, Kit.extrude([Vector2(-34, -36), Vector2(-62, -36), Vector2(-91, -117), Vector2(-52, -117)], 19, 2.4), bright)
	for i in 5:
		var at: Vector2 = Vector2(-54, -56).lerp(Vector2(-72, -106), i / 4.0)
		for w: float in [-9.5, 9.5]:
			_rod(mag, at, w, 1.7, 0.3, true, brass)
	_rod(mag, Vector2(-50, -33.5), 0, 4.8, 18, false, brass)
	var bullet := SphereMesh.new()
	bullet.radius = 0.0045
	bullet.height = 0.018
	var tip := _part(mag, bullet, brass)
	tip.position = Kit.to3(-41, -33.5, 0)
	tip.rotation.x = PI / 2
	_part(mag, Kit.extrude([Vector2(-43, -116), Vector2(-99, -116), Vector2(-102, -121), Vector2(-98, -125), Vector2(-44, -125), Vector2(-41, -121)], 31, 3.0), frame)
