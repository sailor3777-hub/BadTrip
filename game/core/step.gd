extends RefCounted
## Подъём на ступеньку без прыжка. Общий для игрока и врагов.

const FLOOR_MIN_Y := 0.69 # cos(46°)
const MIN_REACH := 0.05 # медленный шаг не достаёт до ступеньки, поэтому тянемся чуть дальше


## Поднимает тело, если впереди ступенька не выше height. Возвращает высоту подъёма.
static func climb(body: CharacterBody3D, motion: Vector3, height: float) -> float:
	motion.y = 0.0
	if motion.length_squared() < 0.000001:
		return 0.0
	var slow := motion.length() < MIN_REACH
	if slow:
		motion = motion.normalized() * MIN_REACH
	var here := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(here, motion, hit) or hit.get_normal().y > FLOOR_MIN_Y:
		return 0.0
	var up := Vector3.UP * height
	if body.test_move(here, up):
		return 0.0
	var raised := here.translated(up)
	if body.test_move(raised, motion):
		return 0.0
	raised = raised.translated(motion)
	if not body.test_move(raised, -up, hit) or hit.get_normal().y < FLOOR_MIN_Y:
		return 0.0
	var rise := height - hit.get_travel().length()
	if rise <= 0.01:
		return 0.0
	body.global_position.y += rise
	if slow: # иначе тело тут же соскользнёт с кромки обратно
		body.global_position += motion
	return rise
