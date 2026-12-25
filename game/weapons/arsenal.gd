extends RefCounted
## Всё оружие игрока. Порядок в списке: клавиши 1–7.
## interval: секунд между выстрелами, bloom: прибавка разброса за выстрел и её предел (градусы),
## recoil: подброс вверх и вбок (градусы), reload: перезарядка в секундах,
## hold: место на экране, shell: размер гильзы, shot: добавки к звуку.

const PISTOL_HOLD := Vector3(0.082, -0.088, -0.36)
const LIST := [
	{"id": "beretta", "name": "БЕРЕТТА", "model": preload("res://weapons/beretta_model.gd"), "auto": false, "holds_open": true,
		"mag": 15, "interval": 0.11, "damage": 25.0, "spread": 0.08, "bloom": 0.55, "bloom_max": 2.4,
		"recoil": Vector2(1.25, 0.3), "kick": 1.0, "reload": 1.45, "hold": PISTOL_HOLD, "shell": Vector3.ONE, "flash": 1.0, "shot": {}},
	{"id": "stechkin", "name": "СТЕЧКИН", "model": preload("res://weapons/stechkin_model.gd"), "auto": true, "holds_open": true,
		"mag": 20, "interval": 0.08, "damage": 19.0, "spread": 0.15, "bloom": 0.6, "bloom_max": 3.0,
		"recoil": Vector2(1.0, 0.45), "kick": 0.75, "reload": 1.55, "hold": PISTOL_HOLD, "shell": Vector3(1, 0.85, 1), "flash": 0.9,
		"shot": {"seed": 18, "bright": 0.7, "low": 54.0, "body": 32.0, "len": 0.45}},
	{"id": "deagle", "name": "DEAGLE", "model": preload("res://weapons/deagle_model.gd"), "auto": false, "holds_open": true,
		"mag": 7, "interval": 0.24, "damage": 60.0, "spread": 0.06, "bloom": 1.6, "bloom_max": 3.4,
		"recoil": Vector2(3.6, 0.7), "kick": 1.9, "reload": 1.8, "hold": Vector3(0.084, -0.092, -0.37), "shell": Vector3(1.35, 1.35, 1.35), "flash": 1.5,
		"shot": {"seed": 50, "bright": 0.62, "low": 34.0, "sweep": 150.0, "body": 17.0, "tail": 5.5, "thump": 11.0, "drive": 2.6, "len": 0.8}},
	{"id": "kedr", "name": "КЕДР", "model": preload("res://weapons/kedr_model.gd"), "auto": true, "holds_open": false,
		"mag": 30, "interval": 0.063, "damage": 15.0, "spread": 0.25, "bloom": 0.42, "bloom_max": 2.8,
		"recoil": Vector2(0.6, 0.4), "kick": 0.5, "reload": 1.75, "hold": Vector3(0.090, -0.112, -0.38), "shell": Vector3(1, 0.85, 1), "flash": 0.8,
		"shot": {"seed": 91, "bright": 0.85, "low": 62.0, "body": 38.0, "tail": 10.0, "len": 0.35}},
	{"id": "mp5", "name": "MP5", "model": preload("res://weapons/mp5_model.gd"), "auto": true, "holds_open": false,
		"mag": 30, "interval": 0.075, "damage": 19.0, "spread": 0.12, "bloom": 0.42, "bloom_max": 1.8,
		"recoil": Vector2(0.55, 0.22), "kick": 0.45, "reload": 2.0, "hold": Vector3(0.085, -0.098, -0.35), "shell": Vector3.ONE, "flash": 0.8,
		"shot": {"seed": 5, "bright": 0.6, "low": 58.0, "body": 34.0, "tail": 9.0, "len": 0.4}},
	{"id": "ak47", "name": "АК-47", "model": preload("res://weapons/ak47_model.gd"), "auto": true, "holds_open": false,
		"mag": 30, "interval": 0.1, "damage": 34.0, "spread": 0.12, "bloom": 0.64, "bloom_max": 2.8,
		"recoil": Vector2(1.35, 0.55), "kick": 0.85, "reload": 2.3, "hold": Vector3(0.085, -0.100, -0.34), "shell": Vector3(1.1, 1.6, 1.1), "flash": 1.3,
		"shot": {"seed": 47, "bright": 0.8, "low": 40.0, "sweep": 170.0, "body": 20.0, "tail": 6.0, "thump": 14.0, "drive": 2.3, "len": 0.65}},
	{"id": "m4", "name": "М-4", "model": preload("res://weapons/m4_model.gd"), "auto": true, "holds_open": true,
		"mag": 30, "interval": 0.08, "damage": 26.0, "spread": 0.08, "bloom": 0.47, "bloom_max": 2.0,
		"recoil": Vector2(0.85, 0.3), "kick": 0.6, "reload": 2.1, "hold": Vector3(0.085, -0.112, -0.34), "shell": Vector3(0.95, 1.7, 0.95), "flash": 1.1,
		"shot": {"seed": 4, "bright": 1.0, "low": 50.0, "sweep": 230.0, "body": 24.0, "tail": 7.0, "thump": 19.0, "drive": 2.1, "len": 0.55}},
]
