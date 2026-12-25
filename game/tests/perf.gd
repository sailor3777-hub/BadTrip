extends Node
## Замер скорости отрисовки без вертикальной синхронизации. Аргумент: сколько врагов (не сохраняется).


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1: # второй аргумент dm: матч
		var rules := preload("res://core/rules.gd")
		rules.deathmatch = true
		rules.opponents = int(args[0])
		rules.minutes = 30.0
		rules.frags = 50
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	if not args.is_empty():
		Tuning.values.enemies = float(args[0])
		main.get_node("Player").health = 1e9
	if args.size() > 2: # третий: номер ствола с нуля
		main.get_node("Player").weapon.select(int(args[2]))
	await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(3.0 if args.is_empty() else 12.0).timeout
	if args.size() > 3: # четвёртый: смотреть в прицел
		main.get_node("Player").weapon.cycle_scope()
		await get_tree().create_timer(0.5).timeout
		print("в прицеле: ", main.get_node("Player").weapon.in_scope)
	var frames := 0
	var gpu := 0.0
	var worst := 0
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 5000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	print("врагов ", get_tree().get_nodes_in_group("enemies").size())
	print("размер %s, FPS %.0f, GPU %.2f мс, худший кадр %.1f мс" % [get_window().size, frames / 5.0, gpu / frames, worst / 1000.0])
	get_tree().quit()
