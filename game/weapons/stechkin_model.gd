extends "res://weapons/gun_model.gd"
## АПС Стечкина: длинный закрытый затвор, бакелитовые щёчки, переводчик огня слева.


func _init() -> void:
	super()
	muzzle = Kit.to3(134, 0, 0)
	eject = Kit.to3(14, 10, 12)
	_poly(slide, [-78, -11, 118, -11, 122, -6, 122, 7, 116, 13, -74, 13, -78, 8], 26, 5, black)
	_box(slide, -66, 11, 112, 14.4, 8, 1, black) # планка вдоль верха
	for w: float in [-13.0, 13.0]:
		for i in 11:
			_poly(slide, [-74 + i * 3.0, -8, -72.6 + i * 3.0, -8, -72.6 + i * 3.0, 7, -74 + i * 3.0, 7], 1.5, 0.5, black, w)
		_box(slide, 30, -6.2, 114, -5.2, 0.5, 0.1, dark, w)
	_box(slide, 0, 0, 38, 9, 1.0, 0.3, bright, 12.9) # окно с кожухом ствола
	_bar(slide, [-36, 2, -28, 3, -18, -3], 5, 3.4, 1.1, small, -14.6)
	_rod(slide, Vector2(-36, 2), -14.6, 5.0, 4.4, true, small)
	_rod(slide, Vector2(-23, 6.4), -13.2, 1.1, 0.5, true, red)
	_rod(slide, Vector2(-28, -6), -13.2, 1.1, 0.5, true, mark)
	_poly(slide, [104, 13, 116, 13, 113, 19.5, 107, 19.5], 3.4, 0.7, small)
	_rod(slide, Vector2(106.8, 17.2), 0, 1.1, 1.0, false, dot)
	_box(slide, -70, 13, -54, 16, 18, 0.8, small)
	_rod(slide, Vector2(-61, 16.5), 0, 5, 19, true, small) # барабанчик прицела
	for w: float in [-5.6, 5.6]:
		_box(slide, -69, 14, -62, 20, 6.6, 0.8, small, w)
		_rod(slide, Vector2(-69.2, 17.4), w, 1.2, 1.0, false, dot)
	_text(slide, "СТЕЧКИН", 5.6, Vector2(76, 1.6), mark, 13.1)
	_text(slide, "9x18", 3.2, Vector2(-1, -7.5), mark, 13.1)

	_rod(self, Vector2(74, 0), 0, 6.6, 118, false, bright)
	_rod(self, Vector2(133.2, 0), 0, 4.6, 0.4, false, dark)
	_grip([Vector2(-78, -11), Vector2(104, -11), Vector2(104, -17), Vector2(96, -23), Vector2(30, -27)], frame, 24, true)
	for w: float in [-12.1, 12.1]:
		_box(self, 40, -19, 96, -17.8, 0.7, 0.2, neon, w)
	var bakelite := steel(Color(0.20, 0.045, 0.018), 0.3, 0.0, 0.0)
	_cheeks(bakelite, 13.6)
	for w: float in [-17.0, 17.0]:
		for i in 7: # рёбра на щёчках
			var at: Vector2 = Vector2(-54, -50).lerp(Vector2(-71, -102), i / 6.0)
			_bar(self, [at.x + 17, at.y, at.x, at.y + 1, at.x - 15, at.y], 1.6, 1.4, 0.4, bakelite, w)
		_rod(self, Vector2(-61, -74), w * 1.02, 6.0, 1.4, true, small)
		_rod(self, Vector2(-61, -74), w * 1.05, 4.0, 1.4, true, neon)
		_rod(self, Vector2(-61, -74), w * 1.06, 2.9, 1.5, true, small)
	_guard(frame, 9)
	_bar(self, [-34, -14, -10, -15, 14, -17], 4.4, 2.6, 0.9, small, -12.8)
	_trigger(small)
	_hammer_ring()
	_poly(mag, [-34, -36, -62, -36, -91, -117, -52, -117], 18, 2.4, bright)
	_round(-41, -33.5)
	_poly(mag, [-44, -116, -99, -116, -104, -121, -99, -125, -45, -125, -42, -121], 27, 3, small)
