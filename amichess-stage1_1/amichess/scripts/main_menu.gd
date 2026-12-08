extends Control
## Главное меню Amichess. На этапе 1 кнопки режимов отключены:
## сами режимы появятся на следующих этапах.

const STAGE_NOTE := "Режимы игры появятся на следующих этапах разработки."

@onready var _status: Label = %Status
@onready var _version: Label = %Version


func _ready() -> void:
	_version.text = "Версия %s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	_status.text = STAGE_NOTE
