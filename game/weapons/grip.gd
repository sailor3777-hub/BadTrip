extends RefCounted
## Как руки держат пистолет: места кистей, локти и изгибы пальцев.

const ELBOW := {"r": Vector3(0.10, -0.20, 0.36), "l": Vector3(-0.22, -0.24, 0.30)}
# Куда тянутся кончики: [вперёд, вверх, вправо] в миллиметрах от нуля модели.
const TOUCH := {
	"r": {"index": Vector3(13, -42, 0), "thumb": Vector3(0, -20, -25)},
	"l": {"thumb": Vector3(36, -26, -25)},
}
# Левая рука при перезарядке: пояс за магазином и ладонь под пяткой магазина.
const BELT := Vector3(-0.16, -0.34, 0.16)
const PALM_CURLS := {
	"thumb": [0.1, 0.3, 0.3, 0.0], "index": [0.45, 0.5, 0.3, 0.0], "middle": [0.5, 0.55, 0.3, 0.0],
	"ring": [0.55, 0.6, 0.35, 0.0], "pinky": [0.6, 0.65, 0.4, 0.0],
}
const MAG_BASE := Vector3(0, -0.125, 0.071) # пятка вставленного магазина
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


## Левая кисть держит магазин снизу; at: на сколько магазин отнесён от рукояти.
static func under_mag(at: Vector3) -> Transform3D:
	var palm := Vector3(0, 0.96, -0.27).normalized()
	var fingers := Vector3(0.75, 0.0, -0.66)
	fingers = (fingers - palm * fingers.dot(palm)).normalized()
	return Transform3D(Basis(palm, fingers, palm.cross(fingers)), MAG_BASE + at - palm * 0.017 - fingers * 0.072)


static func hand(s: String) -> Transform3D:
	if s == "r":
		# Ладонь справа, пальцы вперёд, большой палец сверху.
		var b := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
		return Transform3D(Basis(Vector3.UP, 0.06) * Basis(Vector3.RIGHT, -0.12) * b, Vector3(0.031, -0.050, 0.156))
	# Левая поверх правой, пальцы смотрят вперёд и вниз.
	var b := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	return Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, -0.55) * b, Vector3(-0.060, -0.041, 0.106))
