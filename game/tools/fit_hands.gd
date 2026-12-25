extends SceneTree
## Подбирает изгибы пальцев так, чтобы они легли на пистолет и не проходили сквозь него.
## Запуск: godot --headless --path game -s res://tools/fit_hands.gd. Печатает словари для weapons/grip.gd.

const Hands = preload("res://weapons/hands.gd")
const Grip = preload("res://weapons/grip.gd")
const LIMITS := [Vector2(-0.1, 1.6), Vector2(0.05, 1.8), Vector2(0.05, 1.2), Vector2(-0.2, 0.2)]
const THUMB_LIMITS := [Vector2(-0.6, 0.9), Vector2(-0.3, 0.9), Vector2(-0.3, 1.0), Vector2(-0.9, 0.9)]
const RADIUS := {"thumb": 10.5, "index": 9.5, "middle": 9.5, "ring": 9.0, "pinky": 8.5}

# Профили пистолета: полуширина и контур в миллиметрах (см. beretta_model.gd)
const SOLIDS := [
	[17.0, [Vector2(-22, -36), Vector2(-78, -36), Vector2(-85, -66), Vector2(-99, -116), Vector2(-46, -116), Vector2(-35, -70)]],
	[13.0, [Vector2(-78, 12), Vector2(120, 12), Vector2(98, -16), Vector2(88, -25), Vector2(30, -27), Vector2(-18, -29), Vector2(-79, -36), Vector2(-92, -18)]],
	[5.5, [Vector2(36, -26), Vector2(41, -26), Vector2(47, -48), Vector2(41, -59), Vector2(-8, -62), Vector2(-28, -50), Vector2(-28, -44), Vector2(-8, -56), Vector2(37, -55), Vector2(42, -46)]],
]

var hands: Hands
var solids := []
var wrapped: Array[PackedVector3Array] = [] # пальцы правой руки, поверх которых ложится левая


func _initialize() -> void:
	seed(3)
	hands = Hands.new()
	root.add_child(hands)
	await process_frame
	if "long" in OS.get_cmdline_user_args():
		for id: String in ["mp5", "ak47", "m4", "sniper"]:
			var gun: Node3D = load("res://weapons/%s_model.gd" % id).new()
			solids.clear()
			for row: Array in gun.solids:
				solids.append([row[0], PackedVector2Array(row[1])])
			hands.place("l", Grip.fore(gun.support), Grip.ELBOW.long)
			print("== ", id)
			for f: String in Hands.FINGERS:
				_fit("l", f, true)
			gun.free()
		quit()
		return
	for row: Array in SOLIDS:
		solids.append([row[0], PackedVector2Array(row[1])])
	for s: String in ["r", "l"]:
		hands.place(s, Grip.hand(s), Grip.ELBOW[s])
		for f: String in ["middle", "ring", "pinky", "index", "thumb"]:
			_fit(s, f)
		if s == "r":
			for f: String in Hands.FINGERS:
				wrapped.append(hands.joints("r", f))
	quit()


var free_thumb := false # на цевье большой палец просто прилегает, без своей цели


func _fit(s: String, f: String, on_fore := false) -> void:
	free_thumb = on_fore
	var limits: Array = (THUMB_LIMITS if f == "thumb" else LIMITS).duplicate()
	if s == "r" and f == "index":
		limits[0] = Vector2(-0.35, 1.0)
	var top := []
	var top_cost := INF
	for start in 8:
		var found := _search(s, f, limits)
		if found[1] < top_cost:
			top = found[0]
			top_cost = found[1]
	hands.bend(s, f, top)
	print('%s "%s": [%.2f, %.2f, %.2f, %.2f],  # %.1f' % [s, f, top[0], top[1], top[2], top[3], top_cost])


func _search(s: String, f: String, limits: Array) -> Array:
	var best := []
	for k in 4:
		best.append(randf_range(limits[k].x, limits[k].y))
	var cost := _cost(s, f, best)
	var step := 0.5
	for i in 1000:
		if i % 100 == 99:
			step *= 0.6
		var trial := best.duplicate()
		for k in 4:
			trial[k] = clampf(trial[k] + randfn(0.0, step) * (0.4 if k == 3 else 1.0), limits[k].x, limits[k].y)
		var c := _cost(s, f, trial)
		if c < cost:
			cost = c
			best = trial
	return [best, cost]


func _cost(s: String, f: String, curl: Array) -> float:
	hands.bend(s, f, curl)
	var j := hands.joints(s, f)
	var r: float = RADIUS[f] * Hands.SIZE
	var sum := 0.0
	for k in 3:
		for t: float in [0.33, 0.66, 1.0]:
			var d := _distance(j[k].lerp(j[k + 1], t)) - r
			sum += d * d * 6.0 if d < 0.0 else (d * k if free_thumb or not Grip.TOUCH[s].has(f) else 0.0) # внутрь нельзя, снаружи поближе
	if not free_thumb and Grip.TOUCH[s].has(f):
		var tip := Vector3(j[3].x, j[3].y, j[3].z) * 1000.0
		var goal: Vector3 = Grip.TOUCH[s][f]
		var want := Vector3(goal.z, goal.y, -goal.x)
		if f == "index": # на спуск жмёт подушечка, а не самый кончик
			tip = Geometry3D.get_closest_point_to_segment(want, j[2] * 1000.0, j[3] * 1000.0)
			sum += absf(j[3].x) * 1000.0 # и далеко за скобу не торчит
		sum += tip.distance_to(want) * (12.0 if f == "index" else 3.0)
	sum += 25.0 * absf(curl[2] - curl[1] * 0.6) + 40.0 * absf(curl[3]) # палец гнётся плавно
	return sum


func _distance(p: Vector3) -> float:
	var at := Vector2(-p.z, p.y) * 1000.0
	var w := absf(p.x) * 1000.0
	var near := INF
	for row: Array in solids:
		var poly: PackedVector2Array = row[1]
		var d := INF
		for i in poly.size():
			d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, poly[i], poly[(i + 1) % poly.size()])))
		if Geometry2D.is_point_in_polygon(at, poly):
			d = -d
		var side: float = w - row[0]
		near = minf(near, Vector2(maxf(d, 0.0), maxf(side, 0.0)).length() + minf(maxf(d, side), 0.0))
	for line in wrapped:
		for k in 3:
			near = minf(near, p.distance_to(Geometry3D.get_closest_point_to_segment(p, line[k], line[k + 1])) * 1000.0 - 9.0)
	return near
