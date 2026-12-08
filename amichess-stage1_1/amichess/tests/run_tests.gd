extends SceneTree
## Запуск: godot --headless --path . -s res://tests/run_tests.gd
## Код выхода 0 — все тесты прошли, 1 — есть ошибки.

const CASES_DIR := "res://tests/cases/"


func _init() -> void:
	var dir := DirAccess.open(CASES_DIR)
	if dir == null:
		printerr("Не найдена папка %s" % CASES_DIR)
		quit(1)
		return

	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()

	var tests_run := 0
	var checks_total := 0
	var failed := 0

	for f in files:
		var script = load(CASES_DIR + f)
		if script == null or not script.can_instantiate():
			printerr("НЕ ЗАГРУЗИЛСЯ: %s (ошибка в скрипте)" % f)
			failed += 1
			continue
		var tc = script.new()
		for m in tc.get_method_list():
			var method_name: String = m["name"]
			if not method_name.begins_with("test_"):
				continue
			tc.failures.clear()
			tc.call(method_name)
			tests_run += 1
			if tc.failures.is_empty():
				print("  ok   %s::%s" % [f, method_name])
			else:
				failed += 1
				print("  FAIL %s::%s" % [f, method_name])
				for msg in tc.failures:
					print("       - %s" % msg)
		checks_total += tc.checks

	print("Тестов: %d, проверок: %d, провалено: %d" % [tests_run, checks_total, failed])
	if tests_run == 0:
		printerr("Не выполнено ни одного теста")
		failed += 1
	quit(1 if failed > 0 else 0)
