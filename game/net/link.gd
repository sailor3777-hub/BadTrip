extends RefCounted
## Связь клиента и сервера. Сервер слушает один порт сразу двумя способами: UDP (ENet) для своей сети
## и проброса порта, WebSocket для туннелей вроде Cloudflare, которые UDP не пропускают.
## Пакет: байт с номером сообщения, дальше либо var_to_bytes, либо плотная упаковка (STATE и SNAP).

signal joined(who: Array) ## [канал, номер]; у клиента: сервер ответил
signal left(who: Array)
signal message(who: Array, op: int, data: PackedByteArray)

const PORT := 9999
const VERSION := 4 # менять, когда меняются сообщения или карта: разные версии друг друга не поймут
const MAX_PEERS := 32
const MAX_FROM_CLIENT := 1024 # байт: больше честному клиенту не нужно

enum {
	# от клиента
	HELLO, STATE, FIRE, RELOADED,
	# от сервера
	WELCOME, REFUSE, ROSTER, SNAP, SPAWN, HURT, HEALED, HIT, SHOT, BOLT, FLINCH, KILL, KIT, OVER, NEW_MATCH, MOVE_BACK,
	# в обе стороны
	PING,
}

var server := false
var hold := false # меню отдало связь игре: всё новое копится до загрузки карты
var lag := 0.0 # для проверок: добавочная задержка входящих, секунд
var _peers: Array[MultiplayerPeer] = []
var _late: Array[Array] = []


func host(port: int) -> Error:
	server = true
	var udp := ENetMultiplayerPeer.new()
	var err := udp.create_server(port, MAX_PEERS) # адрес по умолчанию "*": все сетевые карты, 0.0.0.0
	if err != OK:
		return err
	var web := WebSocketMultiplayerPeer.new()
	err = web.create_server(port)
	if err != OK:
		udp.close()
		return err
	_add(udp)
	_add(web)
	return OK


## Адрес: "192.168.1.5", "имя:порт", "ws://...", "wss://..." или ссылка туннеля "https://...".
func join(address: String) -> Error:
	address = address.strip_edges()
	if address.begins_with("https://"):
		address = "wss://" + address.trim_prefix("https://")
	elif "trycloudflare.com" in address and not "://" in address:
		address = "wss://" + address
	if address.begins_with("ws://") or address.begins_with("wss://"):
		var web := WebSocketMultiplayerPeer.new()
		web.inbound_buffer_size = 1 << 20 # пока грузится карта, снимки мира копятся
		web.max_queued_packets = 8192
		var err := web.create_client(address)
		if err == OK:
			_add(web)
		return err
	var name_part := address
	var port := PORT
	if address.count(":") == 1:
		name_part = address.get_slice(":", 0)
		if not address.get_slice(":", 1).is_valid_int():
			return ERR_INVALID_PARAMETER
		port = address.get_slice(":", 1).to_int()
	if name_part == "" or port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var udp := ENetMultiplayerPeer.new()
	var err := udp.create_client(name_part, port)
	if err == OK:
		_add(udp)
	return err


func _add(peer: MultiplayerPeer) -> void:
	_peers.append(peer)
	var i := _peers.size() - 1
	peer.peer_connected.connect(func(id: int) -> void: joined.emit([i, id]))
	peer.peer_disconnected.connect(func(id: int) -> void: left.emit([i, id]))


func connected() -> bool:
	return not _peers.is_empty() and _peers[0].get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func closed() -> bool:
	return _peers.is_empty() or _peers[0].get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED


func poll() -> void:
	for i in _peers.size():
		if i >= _peers.size():
			return # закрыли во время разбора
		var peer := _peers[i]
		peer.poll()
		while peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and peer.get_available_packet_count() > 0:
			var from := peer.get_packet_peer()
			var data := peer.get_packet()
			if data.is_empty() or (server and data.size() > MAX_FROM_CLIENT):
				continue
			if lag > 0.0 or hold or not _late.is_empty(): # свежее не должно обогнать накопленное
				_late.append([Time.get_ticks_msec() + lag * 1000.0, [i, from], data])
			else:
				message.emit([i, from], data[0], data.slice(1))
	while not hold and not _late.is_empty() and _late[0][0] <= Time.get_ticks_msec():
		var one: Array = _late.pop_front()
		message.emit(one[1], one[2][0], one[2].slice(1))


## Клиент шлёт серверу: who = [0, 1].
func send(who: Array, op: int, body: Variant = null, reliable := true) -> void:
	var data := PackedByteArray([op])
	data.append_array(body if body is PackedByteArray else var_to_bytes(body))
	var peer := _peers[who[0]] if who[0] < _peers.size() else null
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	peer.set_target_peer(who[1])
	peer.put_packet(data)


func to_server(op: int, body: Variant = null, reliable := true) -> void:
	send([0, 1], op, body, reliable)


func kick(who: Array) -> void:
	_peers[who[0]].disconnect_peer(who[1])


func close() -> void:
	for peer in _peers:
		peer.close()
	_peers.clear()
	_late.clear()


## Данные чужие: разбираем без объектов и проверяем, что это список нужных типов.
static func unpack(data: PackedByteArray, types: Array) -> Array:
	if data.size() < 4:
		return []
	var v: Variant = bytes_to_var(data)
	if not v is Array or v.size() != types.size():
		return []
	for i in types.size():
		if typeof(v[i]) != types[i]:
			return []
		if (v[i] is Vector3 or v[i] is float) and not is_finite(v[i].length_squared() if v[i] is Vector3 else v[i]):
			return []
	return v
