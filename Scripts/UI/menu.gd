extends CanvasLayer
class_name Menu

@export var contact_url := "https://karnes-development.de/de#kontakt"
@export var play_text := "Spielen"
@export var continue_text := "Weiterspielen"

@export_group("Nodes")
@export var start_card: PanelContainer
@export var play_button: Button
@export var restart_button: Button
@export var quit_button: Button
@export var finish_card: PanelContainer
@export var pause_screen: ColorRect


func _ready() -> void:
	GameManager.level_loaded.connect(_on_level_loaded)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.paused_changed.connect(_on_paused_changed)
	quit_button.visible = not OS.has_feature("web")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if get_tree().paused:
		GameManager.resume()
	else:
		GameManager.pause()
	get_viewport().set_input_as_handled()


func _show_continue(can_continue: bool) -> void:
	play_button.text = continue_text if can_continue else play_text
	restart_button.visible = can_continue


func _on_level_loaded(_level: LevelData) -> void:
	_show_continue(GameManager.level_index > 0)


func _on_state_changed(state: GameManager.State) -> void:
	start_card.visible = state == GameManager.State.MENU
	finish_card.visible = state == GameManager.State.FINISHED
	if state == GameManager.State.BUILDING:
		_show_continue(true)


func _on_paused_changed(is_paused: bool) -> void:
	pause_screen.visible = is_paused


func _on_play_button_pressed() -> void:
	GameManager.play()


func _on_restart_button_pressed() -> void:
	GameManager.restart()


func _on_resume_button_pressed() -> void:
	GameManager.resume()


func _on_menu_button_pressed() -> void:
	GameManager.open_menu()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _on_contact_button_pressed() -> void:
	OS.shell_open(contact_url)
