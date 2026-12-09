extends "res://tests/test_case.gd"


func test_menu_texts_are_russian() -> void:
	var scene = load("res://scenes/main_menu.tscn")
	check(scene != null, "Сцена меню загружается")
	if scene == null:
		return
	var menu = scene.instantiate()
	var expected := {
		"BtnComputer": "Играть с компьютером",
		"BtnLocal": "Вдвоём на одном телефоне",
		"BtnHost": "Создать игру",
		"BtnJoin": "Подключиться",
		"BtnSettings": "Настройки",
	}
	for node_name in expected:
		var b = menu.find_child(node_name, true, false)
		check(b != null, "Кнопка есть: %s" % node_name)
		if b != null:
			check_eq(b.text, expected[node_name], "Текст кнопки %s" % node_name)
	var local = menu.find_child("BtnLocal", true, false)
	if local != null:
		check(not local.disabled, "Кнопка «Вдвоём на одном телефоне» доступна")
	menu.free()


func test_game_scene_loads() -> void:
	var scene = load("res://scenes/game_screen.tscn")
	check(scene != null, "Сцена игры загружается")
	if scene != null:
		var node = scene.instantiate()
		check(node != null, "Сцена игры создаётся")
		if node != null:
			node.free()
