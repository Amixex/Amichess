extends Control
## Главное меню Amichess. Остальные режимы появятся на следующих этапах.

const STAGE_NOTE := "Остальные режимы появятся на следующих этапах разработки."
const GAME_SCENE := "res://scenes/game_screen.tscn"

@onready var _status: Label = %Status
@onready var _version: Label = %Version
@onready var _btn_local: Button = %BtnLocal


func _ready() -> void:
	_version.text = "Версия %s" % ProjectSettings.get_setting("application/config/version", "0.2.0")
	_status.text = STAGE_NOTE
	_btn_local.pressed.connect(_on_local_pressed)


func _on_local_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
