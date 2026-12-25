extends RefCounted
## Как руки держат пистолет: места кистей, локти и изгибы пальцев.

const ELBOW := {"r": Vector3(0.10, -0.20, 0.36), "l": Vector3(-0.22, -0.24, 0.30), "long": Vector3(-0.27, -0.30, 0.06)}
# Куда тянутся кончики: [вперёд, вверх, вправо] в миллиметрах от нуля модели.
const TOUCH := {
	"r": {"index": Vector3(13, -42, 0), "thumb": Vector3(0, -20, -25)},
	"l": {"thumb": Vector3(36, -26, -25)},
}
# Левая рука при перезарядке: пояс за магазином и ладонь под пяткой магазина.
const BELT := Vector3(-0.16, -0.34, 0.16)
# Левая рука на цевье у автоматов, подобрано tools/fit_hands.gd -- long
const LONG := {
	"sniper": {
		"thumb": [0.01, -0.25, -0.26, -0.06],
		"index": [0.77, 1.15, 0.69, -0.00],
		"middle": [1.46, 0.65, 0.29, 0.00],
		"ring": [1.60, 0.58, 0.35, -0.00],
		"pinky": [1.60, 0.69, 0.35, 0.05],
	},
	"mp5": {
		"thumb": [-0.16, 0.00, 0.01, -0.16],
		"index": [0.74, 1.03, 0.62, -0.20],
		"middle": [1.35, 0.67, 0.40, 0.00],
		"ring": [1.60, 0.45, 0.27, -0.00],
		"pinky": [1.60, 0.55, 0.32, 0.00],
	},
	"ak47": {
		"thumb": [-0.32, 0.21, 0.99, -0.00],
		"index": [0.77, 1.10, 0.66, -0.20],
		"middle": [1.48, 0.59, 0.10, -0.00],
		"ring": [1.60, 0.60, 0.11, 0.00],
		"pinky": [1.60, 0.76, 0.05, 0.00],
	},
	"m4": {
		"thumb": [-0.13, -0.28, -0.15, 0.01],
		"index": [0.83, 0.93, 0.54, -0.00],
		"middle": [1.41, 0.53, 0.32, -0.00],
		"ring": [1.60, 0.41, 0.25, 0.00],
		"pinky": [1.60, 0.60, 0.05, 0.00],
	},
}
# Правая рука на рукоятке затвора: пальцы крючком.
const BOLT_CURLS := {
	"thumb": [0.2, 0.3, 0.3, 0.0], "index": [0.7, 1.0, 0.6, 0.0], "middle": [0.75, 1.05, 0.6, 0.0],
	"ring": [0.85, 1.1, 0.65, 0.0], "pinky": [0.95, 1.1, 0.65, 0.0],
}
const PALM_CURLS := {
	"thumb": [0.1, 0.3, 0.3, 0.0], "index": [0.45, 0.5, 0.3, 0.0], "middle": [0.5, 0.55, 0.3, 0.0],
	"ring": [0.55, 0.6, 0.35, 0.0], "pinky": [0.6, 0.65, 0.4, 0.0],
}
const CURLS := {
	"r": {
		"middle": [-0.07, 0.52, 0.31, -0.02],
		"ring": [-0.04, 1.55, 0.63, -0.00],
		"pinky": [-0.07, 1.45, 0.56, 0.00],
		"index": [-0.35, 0.99, 0.57, -0.02],
		"thumb": [0.64, -0.30, -0.18, -0.00],
	},
	"l": {
		"middle": [0.87, 0.72, 0.43, 0.00],
		"ring": [0.93, 0.58, 0.35, 0.00],
		"pinky": [1.14, 0.69, 0.42, -0.00],
		"index": [0.11, 1.35, 0.81, -0.19],
		"thumb": [-0.60, 0.44, 0.26, 0.59],
	},
}


## Левая ладонь касается точки at: куда смотрит ладонь и куда пальцы.
static func touch(at: Vector3, palm: Vector3, fingers: Vector3) -> Transform3D:
	palm = palm.normalized()
	fingers = (fingers - palm * fingers.dot(palm)).normalized()
	return Transform3D(Basis(palm, fingers, palm.cross(fingers)), at - palm * 0.017 - fingers * 0.072)


## Правая кисть накрывает шарик затвора справа, пальцы смотрят вперёд и внутрь.
static func on_bolt(knob: Vector3) -> Transform3D:
	var palm := Vector3(-0.85, -0.45, -0.25).normalized()
	var fingers := Vector3(-0.25, 0.1, -0.96)
	fingers = (fingers - palm * fingers.dot(palm)).normalized()
	return Transform3D(Basis(-palm, fingers, (-palm).cross(fingers)), knob - palm * 0.030 - fingers * 0.088)


## Левая кисть под цевьём автомата.
static func fore(at: Vector3) -> Transform3D:
	return touch(at, Vector3(0.28, 0.96, 0), Vector3(0.78, -0.2, -0.58))


## Левая кисть держит магазин снизу; base: где пятка магазина.
static func under_mag(base: Vector3) -> Transform3D:
	return touch(base, Vector3(0, 0.96, -0.27), Vector3(0.75, 0.0, -0.66))


static func hand(s: String) -> Transform3D:
	if s == "r":
		# Ладонь справа, пальцы вперёд, большой палец сверху.
		var b := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
		return Transform3D(Basis(Vector3.UP, 0.06) * Basis(Vector3.RIGHT, -0.12) * b, Vector3(0.031, -0.050, 0.156))
	# Левая поверх правой, пальцы смотрят вперёд и вниз.
	var b := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	return Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, -0.55) * b, Vector3(-0.060, -0.041, 0.106))
