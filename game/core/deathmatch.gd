extends Node
## Правила deathmatch: каждый за себя. Ведёт счёт и время, возвращает убитых ботов.
## В тренировке (Rules.deathmatch = false) ничего не делает.

signal scored(killer: Fighter, victim: Fighter)
signal finished

const Rules = preload("res://core/rules.gd")
const Director = preload("res://enemies/director.gd")
const Body = preload("res://enemies/gunner_body.gd")
const RESPAWN := 3.0
# имя, цвет, внешность
const NAMES := [
	["РУБИН", Color(1.0, 0.08, 0.06), Body.Kind.GUNNER], ["ОПТИМУС", Color(0.1, 1.0, 0.25), Body.Kind.OPTIMUS], ["СПЕЦНАЗ", Color(0.6, 0.15, 1.0), Body.Kind.SPETSNAZ],
	["САПФИР", Color(0.1, 0.3, 1.0), Body.Kind.KIBORG_BLACK], ["КОВБОЙША", Color(1.0, 0.6, 0.0), Body.Kind.COWGIRL], ["БЕЛАЯ", Color(1.0, 0.25, 0.6), Body.Kind.KIBORG_WHITE],
	["ЛАЙМ", Color(0.7, 1.0, 0.0), Body.Kind.GUNNER], ["ОПТИМУС 2", Color(0.85, 0.9, 1.0), Body.Kind.OPTIMUS],
]
const MORE_SPAWNS: Array[Vector3] = [Vector3(0, 0.05, 26), Vector3(-8, 0.05, 29), Vector3(0, 0.05, -1), Vector3(-10, 0.05, 1)]


class Fighter extends RefCounted:
	var name := ""
	var color := Color.WHITE
	var kind := 0 # внешность, Body.Kind
	var kills := 0
	var deaths := 0
	var node: Node3D
	var wait := 0.0
	# Сетевая игра
	var id := 0
	var human := false
	var life := 0


var fighters: Array[Fighter] = [] # нулевой: игрок
var left := 0.0 # секунд до конца
var over := false

@onready var _player: CharacterBody3D = get_node_or_null("../Player")
@onready var _director: Director = get_node("../Director")


func _ready() -> void:
	if not Rules.deathmatch or Rules.online: # в сетевой игре счёт ведёт сервер, см. net/client.gd
		set_physics_process(false)
		return
	left = Rules.minutes * 60.0
	_director.manual = true
	_director.ffa = true
	var me := Fighter.new()
	me.name = "ТЫ"
	me.color = Color("19f0d8")
	me.node = _player
	fighters.append(me)
	for i in Rules.opponents:
		var f := Fighter.new()
		f.name = NAMES[i][0]
		f.color = NAMES[i][1]
		f.kind = NAMES[i][2]
		f.wait = 0.3 + 0.2 * i
		fighters.append(f)
	_player.spawn_picker = pick_spot
	_player.killed.connect(func(by: Node3D) -> void: _on_kill(by, fighters[0]))
	_player.respawn()


func _physics_process(delta: float) -> void:
	if over:
		return
	left = maxf(left - delta, 0.0)
	if left <= 0.0:
		_finish()
		return
	for f in fighters:
		if f.wait > 0.0:
			f.wait -= delta
			if f.wait <= 0.0:
				_bring(f)


## Кто впереди: больше убийств, при равенстве меньше смертей.
func table() -> Array[Fighter]:
	var list := fighters.duplicate()
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return a.kills > b.kills or (a.kills == b.kills and a.deaths < b.deaths))
	return list


## 1 победа, 0 ничья, -1 поражение. Считаются только убийства.
func result() -> int:
	var best := 0
	for f in fighters.slice(1):
		best = maxi(best, f.kills)
	return signi(fighters[0].kills - best)


func _bring(f: Fighter) -> void:
	var g := _director.spawn_at(pick_spot(), f.kind)
	g.paint(f.color)
	f.node = g
	g.died.connect(func() -> void:
		f.wait = RESPAWN
		_on_kill(g.killer, f))


func _on_kill(by: Node3D, victim: Fighter) -> void:
	if over:
		return
	victim.deaths += 1
	var killer: Fighter = null
	for f in fighters:
		if f != victim and is_instance_valid(f.node) and f.node == by:
			killer = f
	if killer:
		killer.kills += 1
	scored.emit(killer, victim)
	if killer and killer.kills >= Rules.frags:
		_finish()


func _finish() -> void:
	over = true
	finished.emit()


## Место подальше от всех живых и, если получается, не у них на виду.
func pick_spot() -> Vector3:
	var best := Vector3.ZERO
	var best_score := -INF
	for s: Vector3 in Director.SPAWNS + MORE_SPAWNS:
		var near := 60.0
		var seen := false
		for f in fighters:
			if not is_instance_valid(f.node) or f.node.dead:
				continue
			near = minf(near, s.distance_to(f.node.global_position))
			var q := PhysicsRayQueryParameters3D.create(f.node.head_point(), s + Vector3.UP * 1.2, 1)
			if _player:
				q.exclude = [_player.get_rid()]
			seen = seen or _director.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		var score := near - (18.0 if seen else 0.0) - (100.0 if near < 4.0 else 0.0) + randf() * 14.0
		if score > best_score:
			best_score = score
			best = s
	return best
