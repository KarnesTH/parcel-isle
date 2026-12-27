extends CanvasLayer
class_name Hud

@export var goal_scene: PackedScene
@export var start_text := "Start"
@export var stop_text := "Stopp"
@export var start_icon: Texture2D
@export var stop_icon: Texture2D
@export var next_text := "Nächstes Level"
@export var again_text := "Nochmal spielen"
## Canvas size in landscape and portrait, keeps the HUD readable on phones.
@export var landscape_size := Vector2i(1280, 720)
@export var portrait_size := Vector2i(600, 1066)

@export_group("Nodes")
@export var number_label: Label
@export var title_label: Label
@export var goals: HBoxContainer
@export var toast: PanelContainer
@export var toast_label: Label
@export var toolbar: PanelContainer
@export var belt_label: Label
@export var start_button: Button
@export var won_panel: PanelContainer
@export var next_button: Button

var _goal_labels: Dictionary[ParcelType, Label] = {}


func _ready() -> void:
	GameManager.level_loaded.connect(_on_level_loaded)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.belts_left_changed.connect(_on_belts_left_changed)
	GameManager.parcel_delivered.connect(_on_parcel_delivered)
	GameManager.message_sent.connect(_on_message_sent)
	get_window().size_changed.connect(_fit_canvas)
	_fit_canvas()


func _fit_canvas() -> void:
	var window := get_window()
	var is_portrait := window.size.y > window.size.x
	window.content_scale_size = portrait_size if is_portrait else landscape_size


## Shows one counter per parcel type of the level.
func _build_goals(level: LevelData) -> void:
	for goal in goals.get_children():
		goal.queue_free()
	_goal_labels.clear()
	for type in level.parcels:
		if type in _goal_labels:
			continue
		var goal := goal_scene.instantiate()
		goals.add_child(goal)
		goal.get_node("Icon").texture = type.icon
		_goal_labels[type] = goal.get_node("Label")


func _on_level_loaded(level: LevelData) -> void:
	number_label.text = "Level %d von %d" % [GameManager.level_index + 1, GameManager.levels.size()]
	title_label.text = level.title
	next_button.text = again_text if GameManager.is_last_level() else next_text
	_build_goals(level)


func _on_state_changed(state: GameManager.State) -> void:
	var is_building := state == GameManager.State.BUILDING
	start_button.text = start_text if is_building else stop_text
	start_button.icon = start_icon if is_building else stop_icon
	won_panel.visible = state == GameManager.State.WON
	toolbar.visible = not won_panel.visible


func _on_belts_left_changed(left: int) -> void:
	belt_label.text = str(left)


func _on_parcel_delivered(type: ParcelType, delivered: int) -> void:
	_goal_labels[type].text = "%d/%d" % [delivered, GameManager.level.parcels.count(type)]


func _on_message_sent(text: String) -> void:
	toast_label.text = text
	toast.visible = not text.is_empty()


func _on_start_button_pressed() -> void:
	if GameManager.state == GameManager.State.BUILDING:
		GameManager.start()
	else:
		GameManager.build()


func _on_next_button_pressed() -> void:
	GameManager.load_next_level()
