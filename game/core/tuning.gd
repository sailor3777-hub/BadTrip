extends Node
## Все настройки управления в одном месте. Меню строится по этому списку.

signal changed

# ключ: [название, по умолчанию, мин, макс, шаг, единица]
const PARAMS := {
	"speed": ["Скорость бега", 10.0, 4.0, 24.0, 0.5, "м/с"],
	"ground_accel": ["Разгон на земле", 10.0, 2.0, 30.0, 0.5, ""],
	"friction": ["Трение", 5.0, 0.0, 15.0, 0.5, ""],
	"strafe_speed": ["Скорость стрейфа", 92.0, 50.0, 100.0, 1.0, "%"],
	"strafe_stop": ["Торможение стрейфа", 8.0, 0.0, 20.0, 0.5, ""],
	"jump_height": ["Высота прыжка", 1.4, 0.4, 5.0, 0.1, "м"],
	"gravity": ["Гравитация", 25.0, 5.0, 60.0, 1.0, "м/с²"],
	"air_control": ["Поворот в воздухе", 1.0, 0.0, 6.0, 0.1, ""],
	"air_accel": ["Разгон в воздухе", 10.0, 0.0, 40.0, 0.5, ""],
	"crouch_speed": ["Скорость в приседе", 40.0, 10.0, 100.0, 5.0, "%"],
	"lean": ["Наклон Q / E", 0.6, 0.0, 1.2, 0.1, "м"],
	"lean_speed": ["Скорость с наклоном", 50.0, 10.0, 100.0, 5.0, "%"],
	"speed_cap": ["Предел скорости", 40.0, 10.0, 80.0, 1.0, "м/с"],
	"sensitivity": ["Чувствительность мыши", 3.0, 0.2, 12.0, 0.1, ""],
	"fov": ["Угол обзора", 105.0, 70.0, 130.0, 1.0, "°"],
	"pistol_recoil": ["Отдача пистолета", 100.0, 0.0, 300.0, 10.0, "%"],
	"pistol_spread": ["Разброс пистолета", 100.0, 0.0, 300.0, 10.0, "%"],
	"volume": ["Громкость", 70.0, 0.0, 100.0, 5.0, "%"],
	"enemies": ["Врагов", 1.0, 0.0, 6.0, 1.0, ""],
	"max_fps": ["Предел FPS", 88.0, 30.0, 500.0, 1.0, ""],
}
const AUTO_HOP_DEFAULT := true
const VSYNC_DEFAULT := false # включение добавляет заметную задержку мыши

var values := {}
var auto_hop := AUTO_HOP_DEFAULT
var vsync := VSYNC_DEFAULT


func _ready() -> void:
	changed.connect(_apply_display)
	reset()
	var cfg := ConfigFile.new()
	if cfg.load(_path()) == OK:
		for key: String in PARAMS:
			var v: Variant = cfg.get_value("controls", key, values[key])
			if v is float or v is int:
				values[key] = clampf(v, PARAMS[key][2], PARAMS[key][3])
		auto_hop = bool(cfg.get_value("controls", "auto_hop", auto_hop))
		vsync = bool(cfg.get_value("controls", "vsync", vsync))
		changed.emit()


func _apply_display() -> void:
	AudioServer.set_bus_volume_linear(0, float(values.volume) / 100.0)
	Engine.max_fps = int(values.max_fps)
	var mode := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != mode:
		DisplayServer.window_set_vsync_mode(mode)


func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)


func reset() -> void:
	for key: String in PARAMS:
		values[key] = PARAMS[key][1]
	auto_hop = AUTO_HOP_DEFAULT
	vsync = VSYNC_DEFAULT
	changed.emit()


func set_value(key: String, v: float) -> void:
	values[key] = v
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	for key: String in PARAMS:
		cfg.set_value("controls", key, values[key])
	cfg.set_value("controls", "auto_hop", auto_hop)
	cfg.set_value("controls", "vsync", vsync)
	var err := cfg.save(_path())
	if err != OK:
		push_warning("Не удалось сохранить настройки: %s" % error_string(err))


# При запуске из проекта файл лежит рядом с игрой: удачные значения легко закрепить.
func _path() -> String:
	return "res://tuning.cfg" if OS.has_feature("editor") else "user://tuning.cfg"
