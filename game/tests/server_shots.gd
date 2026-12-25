extends Node
## Снимки окна сервера: остановлен и с матчем. Аргументы: <папка> port=9895 players=5. Условия в файл не пишутся.


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var s: Control = load("res://server/server.tscn").instantiate()
	add_child(s)
	await wait(1.0)
	s._guns[7].button_pressed = false
	await shot(out + "/server1.png")
	s._toggle.pressed.emit()
	await wait(22.0)
	await shot(out + "/server2.png")
	s.stop()
	await wait(0.3)
	s.start() # порт должен освободиться
	await wait(0.5)
	print("пуск после остановки: ", s.world != null)
	get_tree().quit()


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
