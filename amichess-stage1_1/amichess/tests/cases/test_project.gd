extends "res://tests/test_case.gd"


func test_project_settings() -> void:
	check_eq(ProjectSettings.get_setting("application/config/name"), "Amichess", "Название приложения")
	check_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), 4, "Горизонтальная ориентация (sensor landscape)")
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	check(ResourceLoader.exists(main_scene), "Главная сцена существует: %s" % main_scene)


func test_icons_exist() -> void:
	for p in ["res://icons/icon_192.png", "res://icons/adaptive_fg_432.png", "res://icons/adaptive_bg_432.png", "res://icons/icon_512.png"]:
		check(FileAccess.file_exists(p), "Иконка есть: %s" % p)


func test_all_scripts_compile() -> void:
	var dir := DirAccess.open("res://scripts")
	check(dir != null, "Папка scripts открывается")
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".gd"):
			var s = load("res://scripts/" + f)
			check(s != null and s.can_instantiate(), "Скрипт компилируется: %s" % f)
