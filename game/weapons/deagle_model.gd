extends "res://weapons/gun_model.gd"
## Desert Eagle: огромный трёхгранный ствол неподвижен, затвор ходит за ним.


func _init() -> void:
	super()
	muzzle = Kit.to3(160, 4, 0)
	eject = Kit.to3(4, 18, 12)
	travel = 0.046
	var nickel := steel(Color(0.36, 0.37, 0.40), 0.27, 0.9, 0.0, 0.3)
	# Ствол: широкий низ, скошенный верх с планкой.
	_poly(self, [22, -8, 154, -8, 157, -5, 157, 8, 154, 11, 22, 11], 32, 3, nickel)
	_poly(self, [22, 8, 156, 8, 151, 23, 22, 23], 25, 7, nickel)
	_box(self, 26, 21, 148, 25, 13, 1, nickel)
	for i in 10:
		_box(self, 32 + i * 11.5, 24, 37 + i * 11.5, 27, 13, 0.8, nickel)
	_rod(self, Vector2(157.2, 4), 0, 9.6, 1.4, false, small)
	_rod(self, Vector2(158.0, 4), 0, 7.0, 0.6, false, dark)
	for w: float in [-16.2, 16.2]:
		_poly(self, [56, 0, 146, 0, 150, 4, 146, 8, 56, 8], 0.8, 0.2, small, w)
		_box(self, 60, 3.4, 142, 4.6, 1.4, 0.2, neon, w)
	_poly(self, [140, 26, 152, 24, 148, 32, 143, 32], 4, 0.8, small)
	_rod(self, Vector2(142.8, 30), 0, 1.3, 1.0, false, dot)
	# Затвор.
	_poly(slide, [-86, -11, 20, -11, 20, 18, 14, 24, -78, 24, -86, 14], 33, 5, nickel)
	for w: float in [-16.6, 16.6]:
		for i in 8:
			_poly(slide, [-80 + i * 4.2, -8, -77.6 + i * 4.2, -8, -74.6 + i * 4.2, 14, -77 + i * 4.2, 14], 1.8, 0.6, nickel, w)
		_bar(slide, [-40, 1, -30, 2, -22, 6], 5.4, 3.2, 1.0, small, w * 1.06)
		_rod(slide, Vector2(-40, 1), w * 1.06, 5.0, 4.0, true, small)
	_box(slide, -18, 10, 18, 22, 1.0, 0.3, dark, 15.9)
	_box(slide, -14, 11, 16, 17, 1.4, 0.3, bright, 15.6)
	_box(slide, -74, 22, -58, 26, 22, 1, small)
	for w: float in [-6.4, 6.4]:
		_box(slide, -73, 25, -64, 31.5, 7.4, 0.9, small, w)
		_rod(slide, Vector2(-73.2, 28.6), w, 1.4, 1.0, false, dot)
	_text(self, "BADTRIP .50", 5.2, Vector2(100, -4.2), mark, 16.1)
	# Рамка.
	_grip([Vector2(-84, -11), Vector2(142, -11), Vector2(142, -17), Vector2(132, -24), Vector2(30, -28)], nickel, 28, true)
	_cheeks(_rubber(), 16.0)
	for w: float in [-19.2, 19.2]:
		_rod(self, Vector2(-61, -74), w, 6.4, 1.2, true, small)
		_rod(self, Vector2(-61, -74), w * 1.02, 4.4, 1.0, true, neon)
		_rod(self, Vector2(-61, -74), w * 1.03, 3.2, 1.1, true, small)
	_guard(nickel, 12)
	_bar(self, [-30, -15, -6, -15, 18, -18], 5, 3, 1, small, -15.2)
	_rod(self, Vector2(-24, -36), -15.0, 3.8, 3.4, true, small)
	_trigger(small)
	_hammer_ring()
	_poly(mag, [-32, -36, -64, -36, -93, -117, -50, -117], 21, 2.4, bright)
	_round(-38, -33.5, 24)
	_poly(mag, [-43, -116, -99, -116, -104, -121, -99, -127, -44, -127, -41, -121], 33, 3, small)
