extends Node3D
## Голос корабля: гул корпуса отовсюду, вентиляция и аварийные лампы на своих местах, изредка далёкий скрип металла.

const Synth = preload("res://core/synth.gd")
const Sound = preload("res://core/sound.gd")
const HUM_DB := -19.0
const CREAK_GAP := Vector2(14.0, 34.0) # сек между скрипами

var _creak := AudioStreamPlayer3D.new()
var _wait := 9.0

static var _bank := {}


func _ready() -> void:
	Sound.setup()
	if _bank.is_empty():
		_bank = Synth.ship()
	var hum := AudioStreamPlayer.new()
	hum.stream = _bank.hum
	hum.volume_db = HUM_DB
	hum.autoplay = true
	add_child(hum)
	for pos: Vector3 in [Vector3(-23, 7, 20), Vector3(23, 7, -2), Vector3(-4, 9, -31), Vector3(23, -6, 18), Vector3(23, -6, -20)]:
		_spot(_bank.vent, pos, 5.0, -10.0, 26.0)
	for pos: Vector3 in [Vector3(-3, -1.5, -12.5), Vector3(5, -1.5, -4.5)]:
		_spot(_bank.buzz, pos, 2.5, -16.0, 14.0)
	_creak.unit_size = 30.0
	_creak.volume_db = -21.0
	_creak.bus = Sound.BEHIND # это снаружи, за обшивкой
	add_child(_creak)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(CREAK_GAP.x, CREAK_GAP.y)
		_creak.position = Vector3([-24.0, 24.0].pick_random(), 12.0, randf_range(-30.0, 30.0))
		_creak.stream = _bank.creaks.pick_random()
		_creak.pitch_scale = randf_range(0.8, 1.1)
		_creak.play()


func _spot(stream: AudioStream, pos: Vector3, size: float, db: float, reach: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = stream
	a.position = pos
	a.unit_size = size
	a.volume_db = db
	a.max_distance = reach
	a.bus = Sound.SPACE
	a.pitch_scale = randf_range(0.95, 1.05)
	a.autoplay = true
	add_child(a)
