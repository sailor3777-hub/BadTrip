extends Node
## Сетевая игра у игрока: шлёт своё место и выстрелы, показывает чужих по снимкам с сервера.
## В одиночной игре сразу убирает себя.

const Rules = preload("res://core/rules.gd")
const Link = preload("res://net/link.gd")
const Pack = preload("res://net/pack.gd")
const Puppet = preload("res://net/puppet.gd")
const Bolt = preload("res://enemies/bolt.gd")
const Deathmatch = preload("res://core/deathmatch.gd")

const DELAY := 0.1 # сек: чужие показываются чуть в прошлом, чтобы было между чем сглаживать
const SEND_EVERY := 2 # тиков: 60 раз в секунду
const SILENCE := 10.0 # сек без снимков: связь потеряна

signal ping_changed(ms: int)

var link: Link
var ping := 0
var pause_left := 0.0

var _me := 0
var _life := 0
var _names := {} # номер -> Fighter
var _puppets := {} # номер -> Puppet
var _snaps: Array[Dictionary] = []
var _shift := INF # часы сервера минус наши
var _tick := 0
var _quiet := 0.0
var _kits: Array[Node] = []
var _gone := false

@onready var _player: CharacterBody3D = get_node("../Player")
@onready var _match: Deathmatch = get_node("../Deathmatch")
@onready var _director: Node3D = get_node("../Director")


func _ready() -> void:
	if not Rules.online:
		set_physics_process(false)
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	link = Rules.online
	link.message.connect(_on_message)
	link.hold = false
	link.left.connect(func(_who: Array) -> void: _leave("СВЯЗЬ С СЕРВЕРОМ ПОТЕРЯНА"))
	var hi: Dictionary = Rules.welcome
	_me = hi.id
	Rules.frags = hi.frags
	Tuning.impose(hi.tuning)
	_director.manual = true
	_player.online = true
	_player.weapon.allow(hi.weapons)
	_player.weapon.shot.connect(_on_shot)
	_player.weapon.reloaded.connect(func(i: int) -> void: link.to_server(Link.RELOADED, [i]))
	_kits = get_tree().get_nodes_in_group("medkits")
	for i in _kits.size():
		_kits[i].remote = true
		_kits[i].show_kit(hi.kits[i] if i < hi.kits.size() else true)
	var me := Deathmatch.Fighter.new()
	me.id = _me
	me.name = "ТЫ"
	me.color = Color("19f0d8")
	me.node = _player
	_names[_me] = me
	_match.fighters.append(me)
	if hi.over:
		_on_over.call_deferred(hi.pause)


func _exit_tree() -> void:
	if link:
		link.close()
		Rules.online = null
		Tuning.release()


func _leave(why: String) -> void:
	if _gone:
		return
	_gone = true
	Rules.notice = why
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(Rules.START_MENU)


func now() -> float:
	return Time.get_ticks_usec() / 1e6


## Который час на сервере для того, что мы сейчас видим.
func view_time() -> float:
	return now() + _shift - DELAY


func _physics_process(delta: float) -> void:
	if _gone:
		return
	link.poll()
	_quiet += delta
	if link.closed() or _quiet > SILENCE:
		_leave("СВЯЗЬ С СЕРВЕРОМ ПОТЕРЯНА")
		return
	if _match.over:
		pause_left = maxf(pause_left - delta, 0.0)
	else:
		_match.left = maxf(_match.left - delta, 0.0)
	_show_world()
	_tick += 1
	if _tick % SEND_EVERY == 0 and _life > 0 and not _player.dead and not _match.over:
		link.to_server(Link.STATE, Pack.state(_life, _player.global_position, _player.velocity, _player.yaw, _player.pitch, _player.lean, _player.crouched, _player.weapon.index), false)
	if _tick % 120 == 1:
		var stamp := PackedByteArray()
		stamp.resize(8)
		stamp.encode_double(0, now())
		link.to_server(Link.PING, stamp, false)


func _on_shot(from: Vector3, dir: Vector3) -> void:
	link.to_server(Link.FIRE, [_life, _player.weapon.index, from, dir, view_time()])


# --- Чужие бойцы ---

func _show_world() -> void:
	if _snaps.is_empty():
		return
	var t := view_time()
	while _snaps.size() > 2 and _snaps[1].clock <= t:
		_snaps.pop_front()
	var a := _snaps[0]
	var b: Dictionary = _snaps[1] if _snaps.size() > 1 else a
	var k := clampf((t - a.clock) / maxf(b.clock - a.clock, 0.001), 0.0, 1.0)
	for id: int in b.rows:
		if id == _me:
			continue
		var y: Dictionary = b.rows[id]
		var x: Dictionary = a.rows.get(id, y)
		if x.life != y.life:
			x = y
		var p: Puppet = _puppets.get(id)
		if p and not is_instance_valid(p):
			p = null
		if p == null or p.life != y.life:
			p = _make_puppet(id, y)
		if not p.alive:
			continue
		var row := y.duplicate()
		row.pos = x.pos.lerp(y.pos, k)
		row.vel = x.vel.lerp(y.vel, k)
		row.yaw = lerp_angle(x.yaw, y.yaw, k)
		row.lean = lerpf(x.lean, y.lean, k)
		if x.flags & Pack.AIM and y.flags & Pack.AIM:
			row.aim = x.aim.lerp(y.aim, k)
		p.show_row(row)
	for id: int in _puppets.keys():
		var p: Variant = _puppets[id]
		if not is_instance_valid(p):
			_puppets.erase(id)
		elif p.alive and not b.rows.has(id) and not _names.has(id): # вышел из игры
			p.queue_free()
			_puppets.erase(id)


func _make_puppet(id: int, row: Dictionary) -> Puppet:
	var old: Variant = _puppets.get(id)
	if is_instance_valid(old) and old.alive:
		old.queue_free()
	var p := Puppet.new()
	p.life = row.life
	p.human = row.flags & Pack.HUMAN != 0
	if row.flags & Pack.OPTIMUS:
		p.kind = Puppet.Body.Kind.OPTIMUS
	p.color = _names[id].color if _names.has(id) else Color.WHITE
	p.show_row(row)
	_director.add_child(p)
	_puppets[id] = p
	if _names.has(id):
		_names[id].node = p
	return p


func puppet(id: int) -> Puppet:
	var p: Variant = _puppets.get(id)
	return p if is_instance_valid(p) else null


# --- Сообщения сервера ---

func _on_message(_who: Array, op: int, data: PackedByteArray) -> void:
	if op == Link.SNAP:
		var s := Pack.read_snap(data)
		if s.is_empty() or (not _snaps.is_empty() and s.clock <= _snaps[-1].clock):
			return
		_quiet = 0.0
		var gap: float = s.clock - now()
		if _shift == INF or absf(gap - _shift) > 0.5:
			_shift = gap
		elif _tick < 60: # разбираем накопленное за загрузку: верим самому свежему
			_shift = maxf(_shift, gap)
		else: # самый быстрый пакет точнее всех, поэтому вперёд охотно, назад нехотя
			_shift = lerpf(_shift, gap, 0.2 if gap > _shift else 0.01)
		_snaps.append(s)
		if _match.over:
			pause_left = s.left
		else:
			_match.left = s.left
		return
	if op == Link.PING:
		if data.size() == 8:
			ping = roundi((now() - data.decode_double(0)) * 1000.0)
			ping_changed.emit(ping)
		return
	var m: Variant = bytes_to_var(data)
	if not m is Array:
		return
	match op:
		Link.ROSTER:
			_on_roster(m)
		Link.SPAWN:
			_life = m[0]
			_player.spawn_picker = func() -> Vector3: return m[1]
			_player.respawn()
			if _match.over:
				_on_new_match()
		Link.HURT:
			_player.hurt_by_server(m[0], m[1], m[2])
		Link.HEALED:
			_player.health = m[0]
			_player.healed.emit()
		Link.HIT:
			_player.weapon.confirm(m[0])
		Link.SHOT:
			_on_far_shot(m[0], m[1], m[2], m[3], m[4])
		Link.BOLT:
			var p := puppet(m[0])
			if p == null:
				return
			var bolt := Bolt.new()
			bolt.ghost = true
			bolt.ffa = true
			bolt.player = _player
			bolt.shooter = p
			_director.add_child(bolt)
			bolt.launch(m[1], m[2])
			p.kick()
			p.say("shoot", randf_range(0.93, 1.07))
		Link.FLINCH:
			if puppet(m[0]):
				puppet(m[0]).flinch(m[1], m[2])
		Link.KILL:
			_on_net_kill(m)
		Link.KIT:
			if m[0] < _kits.size():
				_kits[m[0]].show_kit(m[1])
		Link.OVER:
			_on_over(m[0])
		Link.NEW_MATCH:
			_on_new_match()
		Link.MOVE_BACK:
			if m[0] == _life and not _player.dead:
				_player.global_position = m[1]
				_player.velocity = Vector3.ZERO
				_player.reset_physics_interpolation()


func _on_roster(rows: Array) -> void:
	var seen := {}
	for r: Array in rows:
		seen[r[0]] = true
		var f: Deathmatch.Fighter = _names.get(r[0])
		if f == null:
			f = Deathmatch.Fighter.new()
			f.id = r[0]
			_names[r[0]] = f
			_match.fighters.append(f)
		if r[0] != _me:
			f.name = r[1]
			f.color = r[2]
		f.human = r[3]
		f.kills = r[4]
		f.deaths = r[5]
	for id: int in _names.keys():
		if not seen.has(id):
			_match.fighters.erase(_names[id])
			_names.erase(id)
			if puppet(id) and puppet(id).alive:
				puppet(id).queue_free()
				_puppets.erase(id)
	get_node("../MatchHud").refresh()


func _on_net_kill(m: Array) -> void:
	var killer: Deathmatch.Fighter = _names.get(m[0])
	var victim: Deathmatch.Fighter = _names.get(m[2])
	if killer:
		killer.kills = m[1]
	if victim == null:
		return
	victim.deaths = m[3]
	if m[2] != _me and puppet(m[2]):
		puppet(m[2]).fall(m[4], m[5], m[6])
	_match.scored.emit(killer, victim)


func _on_far_shot(id: int, gun: int, to: Vector3, normal: Vector3, body: bool) -> void:
	var p := puppet(id)
	if p == null or not p.is_inside_tree():
		return
	var fx: Node3D = _player.weapon.fx
	fx.tracer(p.muzzle(), to)
	fx.pass_by(p.muzzle(), to)
	if normal != Vector3.ZERO:
		if body:
			fx.body_hit(to, normal)
		else:
			fx.impact(to, normal)
	p.kick()
	p.play_shot(_player.weapon.shot_sound(gun))


func _on_over(pause: float) -> void:
	pause_left = pause
	_match.over = true
	_player.set_physics_process(false)
	_player.weapon.trigger_held = false
	_player.velocity = Vector3.ZERO
	_match.finished.emit()


func _on_new_match() -> void:
	if not _match.over:
		return
	_match.over = false
	_player.set_physics_process(true)
	for f in _match.fighters:
		f.kills = 0
		f.deaths = 0
	get_node("../MatchHud").resume()
