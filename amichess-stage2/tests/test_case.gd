extends RefCounted
## Базовый класс тестов. Наследники объявляют методы test_*.

var failures: Array[String] = []
var checks: int = 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_eq(actual, expected, message: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s: ожидалось %s, получено %s" % [message, str(expected), str(actual)])
