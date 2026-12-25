extends Node3D
## Шаги, прыжки и приземления одного бойца. Ставится ребёнком к игроку, боту или чужому бойцу из сети:
## слушает только его движение, поэтому по сети ничего дополнительно не передаётся.

signal made(kind: String, surface: String, db: float) ## kind: step, jump, land

const Synth = preload("res://core/synth.gd")
const Sound = preload("res://core/sound.gd")
const STRIDE := Vector2(1.0, 2.4) # длина своего шага, м: медленно и на бегу
const FULL_SPEED := 8.0 # с этой скорости шаг самый громкий
const CROUCH_DB := -14.0 # крадущегося почти не слышно
const MIN_GAP := 0.13
const TELEPORT := 2.0 # м за тик: это не движение

## Тело с анимацией шага. Если есть, звук идёт в миг касания ступни.
var body: Node3D
var mine := false # свои шаги звучат не из точки, а «в голове», и тише

var _who: CharacterBody3D
var _players: Array[Node] = []
var _next := 0
var _was := Vector3.INF
var _grounded := true
var _air := 0.0
var _fall := 0.0
var _path := 0.0
var _foot := 0
var _since := 1.0
var _last := -1

static var _bank := {}


func _ready() -> void:
	_who = get_parent()
	process_physics_priority = 1 # после самого бойца
	Sound.setup()
	if _bank.is_empty():
		_bank = Synth.steps()
	for i in 4:
		if mine:
			var a := AudioStreamPlayer.new()
			a.bus = Sound.SPACE
			_players.append(a)
		else:
			var a := AudioStreamPlayer3D.new()
			a.unit_size = 8.0
			a.max_distance = 50.0
			_players.append(a)
		add_child(_players[i])


func _physics_process(delta: float) -> void:
	var at := _who.global_position
	var move := at - _was if _was.is_finite() else Vector3.ZERO
	_was = at
	_since += delta
	if _who.dead or move.length() > TELEPORT:
		_grounded = true
		_air = 0.0
		_fall = 0.0
		_path = 0.0
		return
	var hit := _floor()
	var on := not hit.is_empty() if not mine else _who.is_on_floor()
	var up := move.y / delta
	if on:
		if not _grounded and (_fall > 4.0 or _air > 0.3):
			_make("land", hit, lerpf(-9.0, 1.0, clampf((_fall - 3.0) / 10.0, 0.0, 1.0)))
			_path = 0.0
		else:
			_walk(delta, move, hit)
		_air = 0.0
		_fall = 0.0
	else:
		if _grounded and up > 3.0 and _since > 0.1:
			_make("jump", hit, -5.0)
		_air += delta
		_fall = maxf(_fall, -up)
	_grounded = on


func _walk(delta: float, move: Vector3, hit: Dictionary) -> void:
	var way := Vector2(move.x, move.z).length()
	var speed := way / delta
	var touch := false
	if body:
		var foot := int(floorf(fposmod(body.phase - (0.25 if body.backward() else 0.05), 1.0) * 2.0))
		touch = foot != _foot
		_foot = foot
	elif speed > 0.6:
		_path += way
		if _path >= lerpf(STRIDE.x, STRIDE.y, clampf(speed / 10.0, 0.0, 1.0)):
			_path = 0.0
			touch = true
	else:
		_path = STRIDE.x * 0.6 # первый шаг слышен сразу, как тронулся
	if touch and _since > MIN_GAP:
		_make("step", hit, lerpf(-13.0, 0.0, clampf(speed / FULL_SPEED, 0.0, 1.0)) + (CROUCH_DB if _low() else 0.0))


func _low() -> bool:
	return _who.crouched if "crouched" in _who else false


## Пол под ногами. У своего игрока луч нужен только чтобы узнать, из чего пол.
func _floor() -> Dictionary:
	var at := _who.global_position
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.22, 1)
	q.exclude = [_who.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


func _make(kind: String, hit: Dictionary, db: float) -> void:
	_since = 0.0
	var surface: String = hit.collider.get_meta("surface", "deck") if hit else "deck"
	made.emit(kind, surface, db)
	var list: Array = _bank[("land_" if kind == "land" else "step_") + surface]
	var i := randi() % list.size()
	if i == _last and list.size() > 1:
		i = (i + 1) % list.size()
	_last = i
	var a := _players[_next]
	_next = (_next + 1) % _players.size()
	a.stream = list[i]
	a.volume_db = db + (-15.0 if mine else 0.0)
	var pitch := randf_range(0.93, 1.07) * (1.18 if kind == "jump" else 1.0)
	if mine:
		a.pitch_scale = pitch
		a.play()
	else:
		Sound.play(a, pitch)
