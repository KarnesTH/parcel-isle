extends CanvasLayer
class_name Hud

@export var goal_scene: PackedScene
@export var slot_scene: PackedScene
@export var start_text := "Start"
@export var stop_text := "Stopp"
@export var start_icon: Texture2D
@export var stop_icon: Texture2D
@export var next_text := "Nächstes Level"
@export var finish_text := "Weiter"
@export var sound_icon: Texture2D
@export var muted_icon: Texture2D
## Canvas size in landscape and portrait, keeps the HUD readable on phones.
@export var landscape_size := Vector2i(1280, 720)
@export var portrait_size := Vector2i(600, 1066)

@export_group("Nodes")
@export var top: BoxContainer
@export var index_label: Label
@export var number_label: Label
@export var title_label: Label
@export var goals: HBoxContainer
@export var toast: PanelContainer
@export var toast_label: Label
@export var toolbar: HFlowContainer
@export var start_button: Button
@export var won_panel: PanelContainer
@export var won_label: Label
@export var next_button: Button
@export var sound_button: Button
@export var pause_button: Button

var _goal_labels: Dictionary[ParcelType, Label] = {}
var _slots: Dictionary[PartType, Button] = {}


func _ready() -> void:
	hide()
	GameManager.style_changed.connect(_on_style_changed)
	GameManager.level_loaded.connect(_on_level_loaded)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.part_selected.connect(_on_part_selected)
	GameManager.part_placed.connect(_on_part_changed)
	GameManager.part_returned.connect(_on_part_changed)
	GameManager.parcel_delivered.connect(_on_parcel_delivered)
	GameManager.message_sent.connect(_on_message_sent)
	get_window().size_changed.connect(_fit_canvas)
	_fit_canvas()


func _fit_canvas() -> void:
	var window := get_window()
	var is_portrait := window.size.y > window.size.x
	window.content_scale_size = portrait_size if is_portrait else landscape_size
	top.vertical = is_portrait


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


## Shows one button per part, in front of the start button.
func _build_slots(level: LevelData) -> void:
	for slot: Button in _slots.values():
		slot.queue_free()
	_slots.clear()
	for part in level.parts:
		var slot: Button = slot_scene.instantiate()
		toolbar.add_child(slot)
		toolbar.move_child(slot, _slots.size())
		slot.tooltip_text = part.title
		slot.get_node("Icon").texture = part.icon
		slot.pressed.connect(GameManager.select_part.bind(part))
		_slots[part] = slot
		_on_part_changed(part, level.parts[part])


func _on_style_changed(style: WorldStyle) -> void:
	won_label.text = style.won_title


func _on_level_loaded(level: LevelData) -> void:
	index_label.text = str(GameManager.level_index + 1)
	number_label.text = "Level %d von %d" % [GameManager.level_index + 1, GameManager.levels.size()]
	title_label.text = level.title
	next_button.text = finish_text if GameManager.is_last_level() else next_text
	_build_goals(level)
	_build_slots(level)


func _on_state_changed(state: GameManager.State) -> void:
	visible = state not in [GameManager.State.MENU, GameManager.State.FINISHED]
	var is_building := state == GameManager.State.BUILDING
	start_button.text = start_text if is_building else stop_text
	start_button.icon = start_icon if is_building else stop_icon
	won_panel.visible = state == GameManager.State.WON
	toolbar.visible = not won_panel.visible
	pause_button.visible = not won_panel.visible


func _on_part_selected(part: PartType) -> void:
	for slot_part in _slots:
		_slots[slot_part].set_pressed_no_signal(slot_part == part)


func _on_part_changed(part: PartType, left: int) -> void:
	_slots[part].get_node("Badge/Count").text = str(left)
	_slots[part].get_node("Icon").modulate.a = 1.0 if left > 0 else 0.35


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


func _on_pause_button_pressed() -> void:
	GameManager.pause()


func _on_sound_button_toggled(is_muted: bool) -> void:
	AudioServer.set_bus_mute(0, is_muted)
	sound_button.icon = muted_icon if is_muted else sound_icon
