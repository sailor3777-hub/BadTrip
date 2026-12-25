extends RefCounted
## Что выбрано в главном меню. Живёт между сценами, последний выбор хранится в match.cfg.

const START_MENU := "res://ui/start_menu.tscn"
const GAME := "res://main.tscn"

# ключ: [название, по умолчанию, мин, макс, шаг, единица]
const PARAMS := {
	"opponents": ["Сколько противников", 4.0, 1.0, 8.0, 1.0, ""],
	"frags": ["Счёт для победы", 15.0, 1.0, 50.0, 1.0, ""],
	"minutes": ["Время матча", 10.0, 1.0, 30.0, 1.0, "мин"],
}

const MODES := [["deathmatch", "DEATHMATCH"]]
const MAPS := [["cargo", "ГРУЗОВОЙ ОТСЕК"]]

static var online: RefCounted = null # связь с сервером (net/link.gd), если игра сетевая
static var welcome := {} # что сервер ответил при входе
static var notice := "" # почему вернулись в главное меню
static var nick := "ИГРОК"
static var address := "127.0.0.1"

static var deathmatch := false # false: тренировка с настройкой «Врагов»
static var opponents := 4
static var frags := 15
static var minutes := 10.0


static func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_path("match.cfg")) != OK:
		return
	for key: String in PARAMS:
		var v: Variant = cfg.get_value("deathmatch", key, PARAMS[key][1])
		if v is float or v is int:
			put(key, clampf(v, PARAMS[key][2], PARAMS[key][3]))


static func save() -> void:
	var cfg := ConfigFile.new()
	for key: String in PARAMS:
		cfg.set_value("deathmatch", key, value(key))
	if cfg.save(_path("match.cfg")) != OK:
		push_warning("Не удалось сохранить условия матча")


static func load_net() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_path("net.cfg")) == OK:
		nick = str(cfg.get_value("net", "nick", nick))
		address = str(cfg.get_value("net", "address", address))


static func save_net() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("net", "nick", nick)
	cfg.set_value("net", "address", address)
	if cfg.save(_path("net.cfg")) != OK:
		push_warning("Не удалось сохранить имя и адрес")


static func value(key: String) -> float:
	match key:
		"opponents":
			return opponents
		"frags":
			return frags
	return minutes


static func put(key: String, v: float) -> void:
	match key:
		"opponents":
			opponents = int(v)
		"frags":
			frags = int(v)
		"minutes":
			minutes = v


## Файл настроек: рядом с игрой, а в собранной версии в папке пользователя.
static func _path(file: String) -> String:
	return ("res://" if OS.has_feature("editor") else "user://") + file
