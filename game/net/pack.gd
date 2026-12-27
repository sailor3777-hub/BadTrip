extends RefCounted
## Плотная упаковка того, что летает десятки раз в секунду.

const STATE_SIZE := 28
const ROW := 34

enum { ALIVE = 1, CROUCH = 2, AIM = 4, HUMAN = 8 } # младшие 4 бита, в старших номер вида (Body.Kind)


static func state(life: int, pos: Vector3, vel: Vector3, yaw: float, pitch: float, lean: float, crouch: bool, gun: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(STATE_SIZE)
	b.encode_u8(0, life)
	b.encode_u8(1, (1 if crouch else 0) | gun << 1)
	_vec(b, 2, pos)
	_half(b, 14, vel)
	b.encode_half(20, yaw)
	b.encode_half(22, pitch)
	b.encode_half(24, lean)
	return b


## Пусто, если пакет битый или в нём не числа.
static func read_state(b: PackedByteArray) -> Dictionary:
	if b.size() != STATE_SIZE:
		return {}
	var s := {life = b.decode_u8(0), crouch = b.decode_u8(1) & 1 == 1, gun = b.decode_u8(1) >> 1,
		pos = _get_vec(b, 2), vel = _get_half(b, 14), yaw = b.decode_half(20), pitch = b.decode_half(22), lean = b.decode_half(24)}
	if not (s.pos.is_finite() and s.vel.is_finite() and is_finite(s.yaw) and is_finite(s.pitch) and is_finite(s.lean)):
		return {}
	return s


## Снимок мира. rows: словари с полями id, life, flags, kind, pos, vel, yaw, charge, aim, lean.
static func snap(clock: float, left: float, rows: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(13 + ROW * rows.size())
	b.encode_double(0, clock)
	b.encode_float(8, left)
	b.encode_u8(12, rows.size())
	var at := 13
	for r: Dictionary in rows:
		b.encode_u8(at, r.id)
		b.encode_u8(at + 1, r.life)
		b.encode_u8(at + 2, r.flags | r.kind << 4)
		_vec(b, at + 3, r.pos)
		_half(b, at + 15, r.vel)
		b.encode_half(at + 21, r.yaw)
		b.encode_u8(at + 23, int(clampf(r.charge, 0.0, 1.0) * 255.0))
		_half(b, at + 24, r.aim)
		b.encode_half(at + 30, r.lean)
		at += ROW
	return b


static func read_snap(b: PackedByteArray) -> Dictionary:
	if b.size() < 13 or b.size() != 13 + ROW * b.decode_u8(12):
		return {}
	var rows := {}
	for i in b.decode_u8(12):
		var at := 13 + ROW * i
		rows[b.decode_u8(at)] = {life = b.decode_u8(at + 1), flags = b.decode_u8(at + 2) & 15, kind = b.decode_u8(at + 2) >> 4, pos = _get_vec(b, at + 3), vel = _get_half(b, at + 15),
			yaw = b.decode_half(at + 21), charge = b.decode_u8(at + 23) / 255.0, aim = _get_half(b, at + 24), lean = b.decode_half(at + 30)}
	return {clock = b.decode_double(0), left = b.decode_float(8), rows = rows}


static func _vec(b: PackedByteArray, at: int, v: Vector3) -> void:
	for i in 3:
		b.encode_float(at + i * 4, v[i])


static func _half(b: PackedByteArray, at: int, v: Vector3) -> void:
	for i in 3:
		b.encode_half(at + i * 2, v[i])


static func _get_vec(b: PackedByteArray, at: int) -> Vector3:
	return Vector3(b.decode_float(at), b.decode_float(at + 4), b.decode_float(at + 8))


static func _get_half(b: PackedByteArray, at: int) -> Vector3:
	return Vector3(b.decode_half(at), b.decode_half(at + 2), b.decode_half(at + 4))
