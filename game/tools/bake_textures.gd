extends SceneTree
## Готовит нарисованные png для видеокарты: уменьшенные копии и сжатие BC7. Так игре не нужен импорт при первом запуске.
## Запуск: godot --headless --path game -s res://tools/bake_textures.gd -- <папка с png> [какие: hull_col ...]
## Сами png рисует art_source/cargo_bay/draw_textures.py. Результат: res://world/textures/*.res

const OUT := "res://world/textures/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file: String in DirAccess.get_files_at(args[0]):
		var id := file.get_basename()
		if file.get_extension() != "png" or (args.size() > 1 and not id in args.slice(1)):
			continue
		var img := Image.load_from_file(args[0].path_join(file))
		img.convert(Image.FORMAT_RGBA8)
		img.generate_mipmaps()
		if not id.begins_with("decal"): # надписи движок сам собирает в общий лист
			img.compress(Image.COMPRESS_BPTC)
		var err := ResourceSaver.save(img, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print(id, " ", img.get_size(), " формат ", img.get_format(), " ошибка ", err)
	quit()
