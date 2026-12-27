extends CanvasLayer
class_name Menu

@export var contact_url := "https://karnes-development.de/de#kontakt"
@export var play_text := "Spielen"
@export var continue_text := "Weiterspielen"
## Taps on the logo that open the hidden world and the longest pause between two of them.
@export var secret_taps := 5
@export var tap_pause := 0.8

@export_group("Nodes")
@export var start_card: PanelContainer
@export var logo: TextureRect
@export var title_label: Label
@export var description_label: Label
@export var play_button: Button
@export var restart_button: Button
@export var quit_button: Button
@export var finish_card: PanelContainer
@export var pause_screen: ColorRect

var _taps := 0
var _last_tap := 0
var _pulse: Tween


func _ready() -> void:
	GameManager.style_changed.connect(_on_style_changed)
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


func _on_style_changed(style: WorldStyle) -> void:
	title_label.text = style.title
	title_label.add_theme_font_override("font", style.title_font)
	description_label.text = style.description


## Counts quick taps on the logo and answers each one with a small pulse.
func _on_logo_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var now := Time.get_ticks_msec()
	_taps = _taps + 1 if now - _last_tap < tap_pause * 1000.0 else 1
	_last_tap = now
	if _pulse:
		_pulse.kill()
	logo.pivot_offset = logo.size * 0.5
	_pulse = create_tween()
	_pulse.tween_property(logo, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * (1.0 + _taps * 0.06))
	if _taps == secret_taps:
		_taps = 0
		GameManager.toggle_night()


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
