extends Node3D
## Следит, чтобы врагов было столько, сколько задано в меню, и выпускает новых подальше от игрока.

const Gunner = preload("res://enemies/gunner.gd")
const Body = preload("res://enemies/gunner_body.gd")
const RESPAWN_DELAY := 4.0
const SPAWNS: Array[Vector3] = [
	Vector3(0, 0.05, -29.5), Vector3(-20, 3.05, -24), Vector3(19, 4.05, -26),
	Vector3(-20, 0.05, -4), Vector3(20, 0.05, 1), Vector3(9, 0.05, -29), Vector3(20, 0.05, 28),
]

var manual := false # для проверок: врагов ставит сама проверка
var ffa := false # deathmatch: враги воюют и друг с другом
var kills := 0

var _delay := 1.0
var _count := 0

@onready var _player: CharacterBody3D = get_node_or_null("../Player")


func _ready() -> void:
	if _player:
		_player.respawned.connect(_reset)


func _process(delta: float) -> void:
	if manual:
		return
	var alive := living()
	var want := int(Tuning.values.enemies)
	if alive.size() > want:
		alive[-1].queue_free()
	elif alive.size() < want:
		_delay -= delta
		if _delay <= 0.0:
			_delay = 0.6 if alive.size() + 1 < want else RESPAWN_DELAY
			_count += 1
			spawn_at(_pick_spot(alive), Body.Kind.OPTIMUS if _count % 2 == 0 else Body.Kind.GUNNER)


func living() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is Gunner and n.alive and not n.is_queued_for_deletion())


func spawn_at(pos: Vector3, kind := Body.Kind.GUNNER) -> Gunner:
	var g := Gunner.new()
	g.kind = kind
	g.player = _player
	g.ffa = ffa
	g.position = pos
	g.died.connect(func() -> void:
		kills += 1
		_delay = RESPAWN_DELAY)
	add_child(g)
	return g


func _pick_spot(others: Array) -> Vector3:
	var good: Array[Vector3] = []
	var farthest := SPAWNS[0]
	for s in SPAWNS:
		var dist := s.distance_to(_player.global_position)
		if others.any(func(o: Node3D) -> bool: return o.global_position.distance_to(s) < 2.5):
			continue
		if dist > farthest.distance_to(_player.global_position):
			farthest = s
		var q := PhysicsRayQueryParameters3D.create(_player.head_point(), s + Vector3.UP * 1.2, 1)
		q.exclude = [_player.get_rid()]
		if dist > 18.0 and not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			good.append(s)
	return good.pick_random() if not good.is_empty() else farthest


func _reset() -> void:
	if manual:
		return
	for n in get_children():
		n.queue_free()
	_delay = 1.5
