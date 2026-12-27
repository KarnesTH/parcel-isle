extends CanvasLayer
class_name Menu

@export var contact_url := "https://karnes-development.de/de#kontakt"
@export var play_text := "Spielen"
@export var continue_text := "Weiterspielen"

@export_group("Nodes")
@export var start_card: PanelContainer
@export var play_button: Button
@export var restart_button: Button
@export var finish_card: PanelContainer


func _ready() -> void:
	GameManager.level_loaded.connect(_on_level_loaded)
	GameManager.state_changed.connect(_on_state_changed)


func _on_level_loaded(_level: LevelData) -> void:
	var has_progress := GameManager.level_index > 0
	play_button.text = continue_text if has_progress else play_text
	restart_button.visible = has_progress


func _on_state_changed(state: GameManager.State) -> void:
	start_card.visible = state == GameManager.State.MENU
	finish_card.visible = state == GameManager.State.FINISHED


func _on_play_button_pressed() -> void:
	GameManager.play()


func _on_restart_button_pressed() -> void:
	GameManager.restart()


func _on_contact_button_pressed() -> void:
	OS.shell_open(contact_url)
